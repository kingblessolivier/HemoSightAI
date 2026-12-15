"""Write test fixtures that let the Dart pipeline be checked against Python.

Run: .venv/Scripts/python scripts/make_mobile_fixtures.py

For a few Eyes-defy-anemia photos it saves the upright photo (raw RGB bytes), a worker-like
box (hand-mask bounding box + 15% margin), and what the Python pipeline produces from
them: quality problems, cut-out share, the 128 x 384 model input and the ONNX probability.
mobile/test/pipeline_parity_test.dart runs the Dart port on the same input and compares.

The fixtures contain dataset images, so they are written to mobile/test/fixtures/, which
is in .gitignore (the dataset licence does not allow re-sharing the images).
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "src"))

import numpy as np  # noqa: E402
import onnxruntime as ort  # noqa: E402
import pandas as pd  # noqa: E402

from hemosight import data, paths, preprocess, segment  # noqa: E402
from hemosight.inference import MAX_SIDE  # noqa: E402

OUT = ROOT / "mobile" / "test" / "fixtures"
N = 8


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    eyes = pd.read_csv(paths.DATA_PROCESSED / "eyes_defy.csv")
    eyes = eyes[eyes.usable].sample(N, random_state=1)
    sess = ort.InferenceSession(str(ROOT / "mobile" / "assets" / "model" / "hemosight.onnx"), providers=["CPUExecutionProvider"])
    index = []
    for _, r in eyes.iterrows():
        rgb, m = data.load_eyes_defy_pair(paths.EYES_DEFY_RAW, r.photo, r.palpebral_mask, max_side=1200)
        ys, xs = np.where(m)
        py, px = 0.15 * (ys.max() - ys.min()), 0.15 * (xs.max() - xs.min())
        box = [float(xs.min() - px), float(ys.min() - py), float(xs.max() - xs.min() + 2 * px), float(ys.max() - ys.min() + 2 * py)]
        # same steps as inference.Predictor.predict_bytes
        x0, y0 = max(0, int(np.floor(box[0]))), max(0, int(np.floor(box[1])))
        x1, y1 = min(rgb.shape[1], int(np.floor(box[0] + box[2]))), min(rgb.shape[0], int(np.floor(box[1] + box[3])))
        crop = np.ascontiguousarray(rgb[y0:y1, x0:x1])
        s = MAX_SIDE / max(crop.shape[:2])
        assert s >= 1, "fixture photos are small enough that no 1600-px shrink is needed"
        problems = segment.check_quality(crop)
        item = dict(name=r.patient_id, width=int(rgb.shape[1]), height=int(rgb.shape[0]), box=box)
        if not problems:
            mask = segment.segment_conjunctiva(crop)
            problems = segment.check_quality(crop, mask)
            item["mask_share"] = float(mask.mean())
            (OUT / f"{r.patient_id}_mask.bin").write_bytes(mask.astype(np.uint8).tobytes())
            if not problems:
                inp = preprocess.prepare_conjunctiva(segment.cutout(crop, mask))
                (OUT / f"{r.patient_id}_input.bin").write_bytes(inp.tobytes())
                item["prob"] = float(sess.run(["prob"], {"image": inp[None].astype(np.float32)})[0][0])
        item["problems"] = problems
        (OUT / f"{r.patient_id}_photo.bin").write_bytes(np.ascontiguousarray(rgb).tobytes())
        index.append(item)
        print(item["name"], problems, item.get("prob"))
    (OUT / "index.json").write_text(json.dumps(index, indent=2))
    print(f"wrote {len(index)} fixtures to {OUT}")


if __name__ == "__main__":
    main()
