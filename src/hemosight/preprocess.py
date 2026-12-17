import cv2
import numpy as np
from PIL import Image

from .data import mask

INPUT_SIZE = (128, 384)  # height, width: cut-outs are long crescents
IMAGENET_MEAN = np.array([0.485, 0.456, 0.406], np.float32)
IMAGENET_STD = np.array([0.229, 0.224, 0.225], np.float32)


def eyelid_mask(rgba: np.ndarray) -> np.ndarray:
    """Cut-out pixels minus glare (bright, washed-out spots from flash or light)."""
    hsv = cv2.cvtColor(np.ascontiguousarray(rgba[..., :3]), cv2.COLOR_RGB2HSV)
    glare = (hsv[..., 2] > 245) & (hsv[..., 1] < 25)  # strict: pale tissue is the anemia sign
    return mask(rgba) & ~glare


def _rotate(img: np.ndarray, angle: float, interp) -> np.ndarray:
    h, w = img.shape[:2]
    rot = cv2.getRotationMatrix2D((w / 2, h / 2), angle, 1.0)
    cos, sin = abs(rot[0, 0]), abs(rot[0, 1])
    nw, nh = int(h * sin + w * cos) + 2, int(h * cos + w * sin) + 2
    rot[0, 2] += nw / 2 - w / 2
    rot[1, 2] += nh / 2 - h / 2
    return cv2.warpAffine(img, rot, (nw, nh), flags=interp, borderValue=0)


def align(rgb: np.ndarray, m: np.ndarray) -> tuple[np.ndarray, np.ndarray]:
    """Turn the eyelid so its main axis is horizontal, then crop to it."""
    ys, xs = np.where(m)
    vx, vy = np.linalg.eigh(np.cov(np.c_[xs, ys].T))[1][:, -1]
    a = np.degrees(np.arctan2(vy, vx))
    best = None
    for angle in (a, -a):
        mm = _rotate(m.astype(np.uint8), angle, cv2.INTER_NEAREST) > 0
        yy, xx = np.where(mm)
        ratio = (np.ptp(xx) + 1) / (np.ptp(yy) + 1)
        if best is None or ratio > best[0]:
            best = (ratio, angle)
    rgb_r = _rotate(rgb, best[1], cv2.INTER_LINEAR)
    m_r = _rotate(m.astype(np.uint8), best[1], cv2.INTER_NEAREST) > 0
    yy, xx = np.where(m_r)
    sl = (slice(yy.min(), yy.max() + 1), slice(xx.min(), xx.max() + 1))
    return rgb_r[sl], m_r[sl]


def prepare(rgba: np.ndarray, size=INPUT_SIZE) -> np.ndarray:
    """Cut-out -> uint8 (H, W, 3): glare removed, aligned, black background, letter-boxed."""
    m = eyelid_mask(rgba)
    if m.sum() < 50:
        m = mask(rgba)
    crop, cm = align(np.ascontiguousarray(rgba[..., :3]), m)
    crop = crop.copy()
    crop[~cm] = 0
    h, w = size
    s = min(h / crop.shape[0], w / crop.shape[1])
    nh, nw = max(1, round(crop.shape[0] * s)), max(1, round(crop.shape[1] * s))
    out = np.zeros((h, w, 3), np.uint8)
    y0, x0 = (h - nh) // 2, (w - nw) // 2
    out[y0:y0 + nh, x0:x0 + nw] = np.asarray(Image.fromarray(crop).resize((nw, nh), Image.BILINEAR))
    return out


def prepare_simple(rgba: np.ndarray, size=INPUT_SIZE) -> np.ndarray:
    """Baseline-era input (no glare removal, no alignment), kept to measure the gain."""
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
