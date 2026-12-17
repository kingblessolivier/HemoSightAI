"""API and page tests. Run:  cd app && ../.venv/Scripts/python manage.py test screening

They use a stand-in model (random weights, same architecture) written to a temporary
folder, so they test the plumbing, not the model's accuracy.
"""
import importlib.util
import io
import json
import tempfile
from pathlib import Path
from unittest import mock

import numpy as np
import torch
from django.core.files.uploadedfile import SimpleUploadedFile
from django.test import SimpleTestCase
from PIL import Image

from hemosight.inference import Predictor
from hemosight.models import build_model
from screening import predictor as predictor_module


def _png(arr: np.ndarray) -> bytes:
    buf = io.BytesIO()
    Image.fromarray(arr).save(buf, format="PNG")
    return buf.getvalue()


def crescent_cutout(h=120, w=360) -> np.ndarray:
    """Pink crescent on a transparent background, like the training cut-outs."""
    yy, xx = np.mgrid[0:h, 0:w]
    outer = ((xx - w / 2) / (w / 2)) ** 2 + ((yy - 0) / h) ** 2 <= 1
    inner = ((xx - w / 2) / (w / 2.4)) ** 2 + ((yy + 10) / (h * 0.7)) ** 2 <= 1
    m = outer & ~inner
    rgba = np.zeros((h, w, 4), np.uint8)
    rgba[m] = (200, 110, 110, 255)
    return rgba


def eye_photo(h=400, w=600, dark=False) -> np.ndarray:
    """Synthetic photo: skin-coloured background with a red eyelid band and some texture."""
    rng = np.random.default_rng(0)
    img = np.empty((h, w, 3), np.uint8)
    img[:] = (150, 110, 90)
    img[h // 2 - 40:h // 2 + 40, 100:500] = (190, 70, 80)
    img = np.clip(img.astype(int) + rng.integers(-25, 25, img.shape), 0, 255).astype(np.uint8)
    if dark:
        img = (img * 0.1).astype(np.uint8)
    return img


class ApiTests(SimpleTestCase):
    @classmethod
    def setUpClass(cls):
        super().setUpClass()
        cls.tmp = tempfile.TemporaryDirectory()
        d = Path(cls.tmp.name)
        torch.manual_seed(0)
        torch.save(build_model("mobilenet_v2", pretrained=False).state_dict(), d / "w.pt")
        (d / "model_card.json").write_text(json.dumps({
            "model": "test_model", "backbone": "mobilenet_v2", "weights_file": "w.pt", "threshold": 0.5,
            "train_config": {"dropout": 0.3}, "training_data": "test", "limitations": [],
        }))
        cls.predictor = Predictor(d)
        cls.patch = mock.patch.object(predictor_module, "_predictor", cls.predictor)
        cls.patch.start()

    @classmethod
    def tearDownClass(cls):
        cls.patch.stop()
        cls.tmp.cleanup()
        super().tearDownClass()

    def post(self, data: bytes, name="photo.png", **extra):
        f = SimpleUploadedFile(name, data, content_type="image/png")
        return self.client.post("/api/predict", {"photo": f, **extra})

    def test_health(self):
        r = self.client.get("/api/health")
        self.assertEqual(r.status_code, 200)
        self.assertEqual(r.json()["model"], "test_model")

    def test_missing_file_is_400(self):
        r = self.client.post("/api/predict", {})
        self.assertEqual(r.status_code, 400)
        self.assertFalse(r.json()["ok"])

    def test_not_an_image(self):
        r = self.post(b"this is not an image", name="x.png")
        body = r.json()
        self.assertFalse(body["ok"])
        self.assertEqual(body["problems"], ["not_an_image"])

    def test_cutout_gives_a_label(self):
        body = self.post(_png(crescent_cutout())).json()
        self.assertTrue(body["ok"], body)
        self.assertIn(body["label"], {"likely_anemic", "likely_not_anemic"})
        self.assertTrue(0.0 <= body["probability_anemic"] <= 1.0)
        self.assertTrue(0.5 <= body["confidence"] <= 1.0)
        self.assertIn("rw", body["advice"])
        self.assertLess(body["elapsed_ms"], 3000, "must answer in under 3 seconds")

    def test_photo_with_box(self):
        body = self.post(_png(eye_photo()), crop_x=80, crop_y=140, crop_w=440, crop_h=120).json()
        self.assertTrue(body["ok"], body)
        self.assertLess(body["elapsed_ms"], 3000)

    def test_dark_photo_asks_for_retake(self):
        body = self.post(_png(eye_photo(dark=True))).json()
        self.assertFalse(body["ok"])
        self.assertIn("too_dark", body["problems"])

    def test_tiny_box_asks_for_retake(self):
        body = self.post(_png(eye_photo()), crop_x=10, crop_y=10, crop_w=20, crop_h=20).json()
        self.assertFalse(body["ok"])
        self.assertIn("box_too_small", body["problems"])

    def test_pages_render(self):
        for url in ("/", "/about"):
            self.assertEqual(self.client.get(url).status_code, 200, url)

    def test_html_fallback(self):
        f = SimpleUploadedFile("c.png", _png(crescent_cutout()), content_type="image/png")
        r = self.client.post("/check", {"photo": f})
        self.assertEqual(r.status_code, 200)
        self.assertContains(r, "Likely")


class OnnxBackendTests(SimpleTestCase):
    """The hosted server uses the ONNX backend (D30); it must agree with PyTorch."""

    def test_onnx_matches_torch(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        d = Path(tmp.name)
        spec = importlib.util.spec_from_file_location(
            "export_onnx", Path(__file__).resolve().parents[2] / "scripts" / "export_onnx.py")
        export_onnx = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(export_onnx)
        torch.manual_seed(0)
        net = build_model("mobilenet_v2", pretrained=False).eval()
        torch.save(net.state_dict(), d / "w.pt")
        (d / "model_card.json").write_text(json.dumps({
            "model": "test_model", "backbone": "mobilenet_v2", "weights_file": "w.pt", "threshold": 0.5,
            "train_config": {"dropout": 0.3}, "limitations": ["test"],
        }))
        torch.onnx.export(export_onnx.PhoneModel(net).eval(), (torch.zeros(1, 128, 384, 3),), str(d / "hemosight.onnx"),
                          input_names=["image"], output_names=["prob"], opset_version=17, dynamo=False)
        (d / "model_meta.json").write_text(json.dumps({"model": "test_model", "threshold": 0.5}))

        pt, ox = Predictor(d, backend="torch"), Predictor(d, backend="onnx")
        self.assertEqual(ox.card["limitations"], ["test"], "model card details are kept for /about")
        for raw, box in ((_png(crescent_cutout()), None), (_png(eye_photo()), (80, 140, 440, 120))):
            a, b = pt.predict_bytes(raw, box), ox.predict_bytes(raw, box)
            self.assertTrue(b.ok)
            self.assertAlmostEqual(a.probability, b.probability, places=3)
            self.assertEqual(a.label, b.label)
