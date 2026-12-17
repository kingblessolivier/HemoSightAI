"""Prediction used by the Streamlit app and the Django API. Needs only numpy, OpenCV, Pillow and ONNX Runtime."""
import io
import json
import time
from pathlib import Path

import numpy as np
import onnxruntime as ort
from PIL import Image, ImageOps

from . import segment
from .data import mask
from .features import colour_features
from .paths import MODELS
from .preprocess import prepare
from .texts import ADVICE, NOTE, PROBLEM_TEXT

MAX_SIDE = 1600


def read_image(raw: bytes) -> np.ndarray:
    """Bytes -> RGBA uint8, upright (phones store photos sideways with an EXIF flag)."""
    return np.asarray(ImageOps.exif_transpose(Image.open(io.BytesIO(raw))).convert("RGBA"))


class Predictor:
    def __init__(self, models_dir: Path = MODELS):
        models_dir = Path(models_dir)
        self.meta = json.loads((models_dir / "model_meta.json").read_text())
        self.threshold = float(self.meta["threshold"])
        self.session = ort.InferenceSession(str(models_dir / "hemosight.onnx"), providers=["CPUExecutionProvider"])
        f = models_dir / "fusion.json"
        self.fusion = json.loads(f.read_text()) if self.meta.get("final") == "fusion" and f.exists() else None
        self.needs_age_sex = self.fusion is not None

    def cnn_prob(self, cut: np.ndarray) -> float:
        return float(self.session.run(["prob"], {"image": prepare(cut)[None].astype(np.float32)})[0][0])

    def prob(self, cut, age_months=None, sex=None) -> float:
        p = self.cnn_prob(cut)
        if self.fusion is None:
            return p
        if age_months is None or sex is None:
            raise ValueError("age_months and sex are required by this model")
        p = min(max(p, 1e-4), 1 - 1e-4)
        z = np.r_[np.log(p / (1 - p)), colour_features(cut), float(age_months), float(str(sex).lower().startswith("m"))]
        z = (z - np.array(self.fusion["mean"])) / np.array(self.fusion["scale"])
        return float(1 / (1 + np.exp(-(z @ np.array(self.fusion["coef"]) + self.fusion["intercept"]))))

    def to_cutout(self, rgba, box=None):
        """Ready cut-out (transparent background) is used as is; otherwise segment inside the box."""
        if (rgba[..., 3] < 255).mean() > 0.05:
            return (rgba, []) if mask(rgba).mean() > 0.01 else (None, ["no_conjunctiva"])
        rgb = rgba[..., :3]
        if box is not None:
            x, y, w, h = (int(round(v)) for v in box)
            x, y = max(0, x), max(0, y)
            rgb = rgb[y:y + h, x:x + w]
            if rgb.size == 0:
                return None, ["box_too_small"]
        s = MAX_SIDE / max(rgb.shape[:2])
        if s < 1:
            rgb = np.asarray(Image.fromarray(rgb).resize((round(rgb.shape[1] * s), round(rgb.shape[0] * s)), Image.BILINEAR))
        rgb = np.ascontiguousarray(rgb)
        problems = segment.check_quality(rgb)
        if problems:
            return None, problems
        m = segment.segment_conjunctiva(rgb)
        problems = segment.check_quality(rgb, m)
        return (None, problems) if problems else (segment.cutout(rgb, m), [])

    def predict(self, raw: bytes, box=None, age_months=None, sex=None) -> dict:
        t0 = time.time()
        try:
            rgba = read_image(raw)
        except Exception:
            return self._result(None, ["not_an_image"], t0)
        cut, problems = self.to_cutout(rgba, box)
        if problems:
            return self._result(None, problems, t0)
        res = self._result(self.prob(cut, age_months, sex), [], t0)
        res["cutout"] = cut
        return res

    def _result(self, p, problems, t0):
        ok = not problems
        label = None if not ok else ("likely_anemic" if p >= self.threshold else "likely_not_anemic")
        return dict(ok=ok, label=label, probability_anemic=None if p is None else round(p, 4), threshold=self.threshold,
                    problems=problems, problem_messages=[PROBLEM_TEXT[k] for k in problems],
                    advice=ADVICE[label or "retake"], note=NOTE, model=self.meta["model"],
                    elapsed_ms=int((time.time() - t0) * 1000))
