"""Package the trained models for the apps: one ONNX file (fold ensemble) + fusion.json + model_meta.json.

Run after notebooks/05:  .venv/Scripts/python -m hemosight.export   (from src/)
"""
import json
import sys

import joblib
import numpy as np
import onnxruntime as ort
import torch
from torch import nn

from . import paths
from .models import build_model
from .preprocess import IMAGENET_MEAN, IMAGENET_STD, INPUT_SIZE


class Ensemble(nn.Module):
    """uint8-valued NHWC image -> mean probability over fold models and 4 flips."""

    def __init__(self, nets):
        super().__init__()
        self.nets = nn.ModuleList(nets)
        self.register_buffer("mean", torch.tensor(IMAGENET_MEAN).view(1, 3, 1, 1) * 255.0)
        self.register_buffer("std", torch.tensor(IMAGENET_STD).view(1, 3, 1, 1) * 255.0)

    def forward(self, image):
        x = (image.permute(0, 3, 1, 2) - self.mean) / self.std
        views = torch.cat([x, x.flip(-1), x.flip(-2), x.flip(-1).flip(-2)], 0)
        p = torch.stack([torch.sigmoid(n(views).squeeze(1)) for n in self.nets]).mean(0)
        return p.mean(0, keepdim=True)


def export(models_dir=paths.MODELS, out_dir=paths.MODELS):
    card = json.loads((models_dir / "model_card.json").read_text())
    nets = []
    for backbone, w in card.get("nets") or [(card["backbone"], w) for w in card["fold_weights"]]:
        n = build_model(backbone, pretrained=False)
        n.load_state_dict(torch.load(models_dir / w, map_location="cpu"))
        nets.append(n.eval())
    model = Ensemble(nets).eval()
    h, w = INPUT_SIZE
    onnx_path = out_dir / "hemosight.onnx"
    torch.onnx.export(model, (torch.zeros(1, h, w, 3),), str(onnx_path), input_names=["image"], output_names=["prob"],
                      opset_version=17, dynamo=False)
    x = np.random.default_rng(0).integers(0, 255, (1, h, w, 3)).astype(np.float32)
    diff = abs(float(model(torch.from_numpy(x))[0]) - float(ort.InferenceSession(str(onnx_path)).run(None, {"image": x})[0][0]))
    assert diff < 1e-4, diff

    meta = dict(model=f"hemosight_{card['cnn']}", backbone=card["backbone"], folds=len(nets), threshold=card["threshold"],
                final=card["final"], input=dict(name="image", shape=[1, h, w, 3], range="0-255 RGB, prepared eyelid on black"))
    (out_dir / "model_meta.json").write_text(json.dumps(meta, indent=2))
    if card["final"] == "fusion":
        f = joblib.load(models_dir / "fusion.joblib")
        scaler, lr = f["fusion"][0], f["fusion"][-1]
        (out_dir / "fusion.json").write_text(json.dumps(dict(features=f["feature_names"], mean=scaler.mean_.tolist(),
                                                              scale=scaler.scale_.tolist(), coef=lr.coef_[0].tolist(),
                                                              intercept=float(lr.intercept_[0])), indent=2))
    print(f"wrote {onnx_path} ({onnx_path.stat().st_size / 1e6:.1f} MB), max ONNX/PyTorch difference {diff:.1e}")


if __name__ == "__main__":
    export(*(map(__import__("pathlib").Path, sys.argv[1:3])))
