"""Prediction for the API and the web app.

Load the model once (Predictor), then call predict_* for each photo. Nothing is written to
disk: images are processed in memory and discarded (privacy rule in the project guide).
"""
from __future__ import annotations

import io
import json
import time
from dataclasses import dataclass
from pathlib import Path

import numpy as np
import torch
from PIL import Image, ImageOps

from . import segment
from .data import conjunctiva_mask
from .models import build_model
from .paths import MODELS
from .preprocess import prepare_conjunctiva
from .train import predict_proba

MAX_SIDE = 1600  # photos are shrunk to at most this many pixels on the long side before cropping

ADVICE = {
    "likely_anemic": {
        "en": "Likely anemic. Refer the child for a blood test (hemoglobin).",
        "rw": "Birashoboka ko umwana afite amaraso make. Mwohereze kwa muganga bamupime amaraso (hemoglobine).",
    },
    "likely_not_anemic": {
        "en": "Likely not anemic. If the child shows signs of illness, follow the usual referral rules.",
        "rw": "Birashoboka ko umwana nta maraso make afite. Niba agaragaza ibimenyetso by'uburwayi, kurikiza amabwiriza asanzwe yo kohereza umurwayi.",
    },
    "retake": {
        "en": "Please take the photo again.",
        "rw": "Ongera ufotore.",
    },
}
NOTE = {
    "en": "This is a screening aid, not a diagnosis. Only a blood test confirms anemia.",
    "rw": "Iki ni igikoresho gifasha gusuzuma, si isuzuma rya nyuma. Ikizamini cy'amaraso ni cyo cyonyine cyemeza amaraso make.",
}
PROBLEM_TEXT = {
    "box_too_small": {"en": "The box around the eyelid is too small. Move closer or draw a bigger box.",
                      "rw": "Agasanduku kazengurutse igihenehene ni gato cyane. Egera cyangwa ushushanye agasanduku kanini."},
    "too_dark": {"en": "The photo is too dark. Take it again in daylight.",
                 "rw": "Ifoto yijimye cyane. Ongera uyifate ku manywa ahari urumuri."},
    "too_bright": {"en": "The photo is too bright. Avoid direct sun or flash.",
                   "rw": "Ifoto ifite urumuri rwinshi cyane. Irinde izuba ryinshi cyangwa flash."},
    "blurry": {"en": "The photo is blurry. Hold the phone still and tap to focus.",
               "rw": "Ifoto ntigaragara neza. Fata telefone neza utanyeganyega, ukande kugira ngo ifoto isobanuke."},
    "no_conjunctiva": {"en": "No inner eyelid was found in the box. Pull the lower eyelid down and draw the box around the pink part.",
                       "rw": "Nta gice cy'imbere cy'igihenehene kibonetse. Manura igihenehene cyo hasi hanyuma ushushanye agasanduku ku gice cy'iroza."},
    "not_red_tissue": {"en": "The selected area does not look like the inner eyelid. Draw the box around the pink part inside the lower eyelid.",
                       "rw": "Igice wahisemo ntigisa n'imbere y'igihenehene. Shushanya agasanduku ku gice cy'iroza kiri imbere mu gihenehene cyo hasi."},
    "not_an_image": {"en": "The file is not a photo we can read.", "rw": "Iyi dosiye si ifoto ishobora gusomwa."},
}


@dataclass
class Prediction:
    ok: bool
    label: str | None
    probability: float | None
    threshold: float
    confidence: float | None
    problems: list[str]
    elapsed_ms: int
    model: str

    def to_dict(self) -> dict:
        key = self.label if self.ok else "retake"
        return dict(
            ok=self.ok, label=self.label, probability_anemic=self.probability, threshold=self.threshold,
            confidence=self.confidence, problems=self.problems,
            problem_messages=[PROBLEM_TEXT[p] for p in self.problems],
            advice=ADVICE[key], note=NOTE, model=self.model, elapsed_ms=self.elapsed_ms,
        )


class Predictor:
    """Holds the trained model in memory. Create once per process."""

    def __init__(self, models_dir: Path = MODELS):
        card = json.loads((models_dir / "model_card.json").read_text())
        self.card = card
        self.threshold = float(card["threshold"])
        self.name = card["model"]
        self.model = build_model(card["backbone"], pretrained=False, dropout=card["train_config"]["dropout"])
        self.model.load_state_dict(torch.load(models_dir / card["weights_file"], map_location="cpu", weights_only=True))
        self.model.eval()
        torch.set_num_threads(min(4, torch.get_num_threads()))

    # ---- input handling -------------------------------------------------------------
    @staticmethod
    def read_image(raw: bytes) -> np.ndarray:
        """Bytes -> RGBA uint8, EXIF orientation applied (phones store photos sideways)."""
        im = Image.open(io.BytesIO(raw))
        im = ImageOps.exif_transpose(im)
        return np.asarray(im.convert("RGBA"))

    def _result(self, prob, problems, t0) -> Prediction:
        ms = int((time.time() - t0) * 1000)
        if problems:
            return Prediction(False, None, None, self.threshold, None, problems, ms, self.name)
        label = "likely_anemic" if prob >= self.threshold else "likely_not_anemic"
        # confidence: how far the probability is from the threshold, rescaled to 0.5-1.0
        if prob >= self.threshold:
            conf = 0.5 + 0.5 * (prob - self.threshold) / max(1e-6, 1 - self.threshold)
        else:
            conf = 0.5 + 0.5 * (self.threshold - prob) / max(1e-6, self.threshold)
        return Prediction(True, label, round(float(prob), 4), self.threshold, round(float(conf), 3), [], ms, self.name)

    def _score(self, rgba_cutout: np.ndarray) -> float:
        x = prepare_conjunctiva(rgba_cutout)[None]
        return float(predict_proba(self.model, x, tta=True)[0])

    # ---- public API -------------------------------------------------------------------
    def predict_bytes(self, raw: bytes, box: tuple[int, int, int, int] | None = None) -> Prediction:
        """Predict from uploaded file bytes.

        - If the image has transparency (a ready cut-out, like the training data), it is used as is.
        - Otherwise `box` = (x, y, width, height) in the image's own pixels marks the inner
          eyelid; without a box the whole photo is treated as the box.
        """
        t0 = time.time()
        try:
            rgba = self.read_image(raw)
        except Exception:
            return self._result(None, ["not_an_image"], t0)
        has_alpha = (rgba[..., 3] < 255).mean() > 0.05
        if has_alpha:
            if conjunctiva_mask(rgba).mean() < 0.01:
                return self._result(None, ["no_conjunctiva"], t0)
            return self._result(self._score(rgba), [], t0)
        rgb = rgba[..., :3]
        if box is not None:
            x, y, w, h = (int(round(v)) for v in box)
            x, y = max(0, x), max(0, y)
            w, h = min(w, rgb.shape[1] - x), min(h, rgb.shape[0] - y)
            if w <= 0 or h <= 0:
                return self._result(None, ["box_too_small"], t0)
            rgb = rgb[y:y + h, x:x + w]
        s = MAX_SIDE / max(rgb.shape[:2])
        if s < 1:
            rgb = np.asarray(Image.fromarray(rgb).resize((round(rgb.shape[1] * s), round(rgb.shape[0] * s)), Image.BILINEAR))
        rgb = np.ascontiguousarray(rgb)
        problems = segment.check_quality(rgb)
        if problems:
            return self._result(None, problems, t0)
        mask = segment.segment_conjunctiva(rgb)
        problems = segment.check_quality(rgb, mask)
        if problems:
            return self._result(None, problems, t0)
        return self._result(self._score(segment.cutout(rgb, mask)), [], t0)
