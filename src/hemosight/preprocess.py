"""Image preparation shared by training, evaluation and the web app.

The same function must be used everywhere, otherwise the model sees different input in
the app than it saw in training.

Steps (prepare_conjunctiva):
1. Find the conjunctiva pixels (mask from transparency / near-white background).
2. Crop to their bounding box.
3. Turn the crop so its long side is horizontal (cut-outs come in every orientation).
4. Set everything outside the mask to black.
5. Letter-box into a 1:3 (height:width) canvas, keeping the aspect ratio, and resize to
   INPUT_SIZE. Cut-outs are long crescents; a square canvas would waste most pixels.
"""
from __future__ import annotations

import numpy as np
from PIL import Image

from .data import conjunctiva_mask

INPUT_SIZE = (128, 384)  # (height, width)
IMAGENET_MEAN = np.array([0.485, 0.456, 0.406], dtype=np.float32)
IMAGENET_STD = np.array([0.229, 0.224, 0.225], dtype=np.float32)


def prepare_conjunctiva(rgba: np.ndarray, size: tuple[int, int] = INPUT_SIZE) -> np.ndarray:
    """RGBA cut-out -> RGB uint8 array of shape (size[0], size[1], 3), conjunctiva on black."""
    m = conjunctiva_mask(rgba)
    if not m.any():
        raise ValueError("no conjunctiva pixels found")
    ys, xs = np.where(m)
    crop = rgba[ys.min():ys.max() + 1, xs.min():xs.max() + 1, :3].copy()
    cm = m[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
    crop[~cm] = 0
    if crop.shape[0] > crop.shape[1]:
        crop = np.ascontiguousarray(np.rot90(crop))
    h, w = size
    scale = min(h / crop.shape[0], w / crop.shape[1])
    nh, nw = max(1, round(crop.shape[0] * scale)), max(1, round(crop.shape[1] * scale))
    small = np.asarray(Image.fromarray(crop).resize((nw, nh), Image.BILINEAR))
    canvas = np.zeros((h, w, 3), dtype=np.uint8)
    y0, x0 = (h - nh) // 2, (w - nw) // 2
    canvas[y0:y0 + nh, x0:x0 + nw] = small
    return canvas


def to_tensor_array(rgb: np.ndarray) -> np.ndarray:
    """uint8 HxWx3 -> float32 3xHxW, ImageNet-normalised (what torchvision backbones expect)."""
    x = rgb.astype(np.float32) / 255.0
    x = (x - IMAGENET_MEAN) / IMAGENET_STD
    return np.ascontiguousarray(x.transpose(2, 0, 1))
