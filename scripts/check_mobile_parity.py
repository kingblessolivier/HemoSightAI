"""Score the Dart pipeline's model inputs with ONNX and compare with Python.

Run after `flutter test test/pipeline_parity_test.dart` (which writes *_dart_input.bin):
    .venv/Scripts/python scripts/check_mobile_parity.py
Fails if any probability differs by more than 0.05 or a referral decision flips.
"""
import json
import sys
from pathlib import Path

import numpy as np
import onnxruntime as ort

ROOT = Path(__file__).resolve().parents[1]
FIX = ROOT / "mobile" / "test" / "fixtures"
meta = json.loads((ROOT / "mobile" / "assets" / "model" / "model_meta.json").read_text())
sess = ort.InferenceSession(str(ROOT / "mobile" / "assets" / "model" / "hemosight.onnx"), providers=["CPUExecutionProvider"])
worst, flips = 0.0, 0
for it in json.loads((FIX / "index.json").read_text()):
    if "prob" not in it:
        continue
    x = np.frombuffer((FIX / f"{it['name']}_dart_input.bin").read_bytes(), np.uint8).reshape(1, 128, 384, 3).astype(np.float32)
    p = float(sess.run(["prob"], {"image": x})[0][0])
    d = abs(p - it["prob"])
    flip = (p >= meta["threshold"]) != (it["prob"] >= meta["threshold"])
    worst, flips = max(worst, d), flips + flip
    print(f"{it['name']:10s} python {it['prob']:.4f}  dart {p:.4f}  diff {d:.4f}{'  DECISION FLIP' if flip else ''}")
print(f"max probability difference {worst:.4f}; decision flips {flips}")
sys.exit(1 if worst > 0.05 or flips else 0)
