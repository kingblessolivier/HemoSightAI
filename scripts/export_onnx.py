"""Export the trained HemoSight model to ONNX for the offline phone app (decision D18).

Run:
    .venv/Scripts/python scripts/export_onnx.py            # trained model from models/model_card.json
    .venv/Scripts/python scripts/export_onnx.py --stand-in # random-weights model, only for app development

The exported graph takes what the phone has after the cut-out steps and gives back the
final probability, so the phone needs no PyTorch-specific maths:

    input  "image": float32 [1, 128, 384, 3], RGB values 0-255 (height x width x channel,
                    the letter-boxed conjunctiva on black, exactly preprocess.prepare_conjunctiva)
    output "prob" : float32 [1], probability of anemia

Inside the graph: ImageNet normalisation, channel reorder, the CNN, sigmoid and the
4-flip test-time augmentation (same as train.predict_proba). The script checks that ONNX
Runtime and PyTorch agree on real validation photos before writing the files.

Writes mobile/assets/model/hemosight.onnx and mobile/assets/model/model_meta.json.
"""
from __future__ import annotations

import argparse
import json
import sys
from datetime import date
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "src"))

import numpy as np  # noqa: E402
import onnxruntime as ort  # noqa: E402
import pandas as pd  # noqa: E402
import torch  # noqa: E402
from torch import nn  # noqa: E402

from hemosight import data, paths, preprocess, train as TR  # noqa: E402
from hemosight.models import build_model  # noqa: E402

OUT = ROOT / "mobile" / "assets" / "model"


class PhoneModel(nn.Module):
    """uint8-valued NHWC image -> probability, with normalisation and 4-flip TTA inside."""

    def __init__(self, net: nn.Module):
        super().__init__()
        self.net = net
        self.register_buffer("mean", torch.tensor(preprocess.IMAGENET_MEAN).view(1, 3, 1, 1) * 255.0)
        self.register_buffer("std", torch.tensor(preprocess.IMAGENET_STD).view(1, 3, 1, 1) * 255.0)

    def forward(self, image: torch.Tensor) -> torch.Tensor:
        x = (image.permute(0, 3, 1, 2) - self.mean) / self.std
        views = torch.cat([x, x.flip(-1), x.flip(-2), x.flip(-1).flip(-2)], 0)
        p = torch.sigmoid(self.net(views).squeeze(1))
        return p.mean(0, keepdim=True)


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--stand-in", action="store_true", help="random weights (app development only)")
    args = ap.parse_args()

    if args.stand_in:
        torch.manual_seed(0)
        net = build_model("mobilenet_v2", pretrained=False)
        meta = dict(model="stand-in-random-weights", backbone="mobilenet_v2", threshold=0.5, stand_in=True)
    else:
        card = json.loads((paths.MODELS / "model_card.json").read_text())
        net = build_model(card["backbone"], pretrained=False, dropout=card["train_config"]["dropout"])
        net.load_state_dict(torch.load(paths.MODELS / card["weights_file"], map_location="cpu"))
        meta = dict(model=card["model"], backbone=card["backbone"], threshold=float(card["threshold"]), stand_in=False,
                    validation=card.get("validation"), training_data=card.get("training_data"))
    net.eval()
    phone = PhoneModel(net).eval()

    OUT.mkdir(parents=True, exist_ok=True)
    onnx_path = OUT / "hemosight.onnx"
    h, w = preprocess.INPUT_SIZE
    dummy = torch.zeros(1, h, w, 3)
    torch.onnx.export(phone, (dummy,), str(onnx_path), input_names=["image"], output_names=["prob"],
                      opset_version=17, dynamo=False)

    # parity check on real validation photos
    photos = pd.read_csv(paths.DATA_PROCESSED / "ghana_photos.csv")
    val = photos[photos.split == "val"].head(16)
    imgs = np.stack([preprocess.prepare_conjunctiva(data.load_rgba(paths.GHANA_RAW / f)) for f in val.file])
    p_torch = TR.predict_proba(net, imgs, tta=True)
    sess = ort.InferenceSession(str(onnx_path), providers=["CPUExecutionProvider"])
    p_onnx = np.array([sess.run(["prob"], {"image": im[None].astype(np.float32)})[0][0] for im in imgs])
    diff = float(np.abs(p_torch - p_onnx).max())
    print(f"max |torch - onnx| on {len(imgs)} validation photos: {diff:.2e}")
    if diff > 1e-4:
        raise SystemExit("ONNX output does not match PyTorch; not writing metadata")

    meta.update(input=dict(name="image", shape=[1, h, w, 3], range="0-255 RGB, letter-boxed conjunctiva on black"),
                output=dict(name="prob", meaning="probability of anemia (mean over 4 flips)"),
                exported=str(date.today()), onnx_bytes=onnx_path.stat().st_size, parity_max_abs_diff=diff)
    (OUT / "model_meta.json").write_text(json.dumps(meta, indent=2))
    print(f"wrote {onnx_path} ({onnx_path.stat().st_size / 1e6:.1f} MB) and model_meta.json")


if __name__ == "__main__":
    main()
