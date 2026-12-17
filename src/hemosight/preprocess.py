import numpy as np
from PIL import Image

from .data import mask

INPUT_SIZE = (128, 384)  # height, width: cut-outs are long crescents
IMAGENET_MEAN = np.array([0.485, 0.456, 0.406], np.float32)
IMAGENET_STD = np.array([0.229, 0.224, 0.225], np.float32)


def prepare(rgba: np.ndarray, size=INPUT_SIZE) -> np.ndarray:
    """Cut-out -> uint8 (H, W, 3): crop, long side horizontal, black background, letter-box."""
    m = mask(rgba)
    ys, xs = np.where(m)
    crop = rgba[ys.min():ys.max() + 1, xs.min():xs.max() + 1, :3].copy()
    crop[~m[ys.min():ys.max() + 1, xs.min():xs.max() + 1]] = 0
    if crop.shape[0] > crop.shape[1]:
        crop = np.ascontiguousarray(np.rot90(crop))
    h, w = size
    s = min(h / crop.shape[0], w / crop.shape[1])
    nh, nw = max(1, round(crop.shape[0] * s)), max(1, round(crop.shape[1] * s))
    out = np.zeros((h, w, 3), np.uint8)
    y0, x0 = (h - nh) // 2, (w - nw) // 2
    out[y0:y0 + nh, x0:x0 + nw] = np.asarray(Image.fromarray(crop).resize((nw, nh), Image.BILINEAR))
    return out


def normalise(imgs: np.ndarray) -> np.ndarray:
    """uint8 (N, H, W, 3) -> float32 (N, 3, H, W), ImageNet statistics."""
    x = (imgs.astype(np.float32) / 255.0 - IMAGENET_MEAN) / IMAGENET_STD
    return np.ascontiguousarray(x.transpose(0, 3, 1, 2))
