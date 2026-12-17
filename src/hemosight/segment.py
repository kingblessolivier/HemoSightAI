"""Turn a box drawn on an ordinary photo into a cut-out like the training data, and check quality."""
import cv2
import numpy as np

MIN_BOX_SIDE = 60
DARK_V = 45
BRIGHT_SATURATED = 0.25
BLUR_LAPLACIAN = 5.0
QUALITY_SIDE = 400
MIN_MASK_SHARE = 0.04
MIN_MEAN_A = 140
SEG_MAX_SIDE = 400
PALPEBRAL_BAND = None  # CP-AnemiC cut-outs are already the palpebral rim; the worker draws a tight box
_OPEN = cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (5, 5))
_CLOSE = cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (9, 9))


def redness(rgb):
    return cv2.cvtColor(rgb, cv2.COLOR_RGB2LAB)[..., 1]


def largest_component(mask):
    n, lab, stats, _ = cv2.connectedComponentsWithStats(mask.astype(np.uint8), connectivity=8)
    if n <= 2:
        return mask.astype(bool)
    return lab == 1 + int(np.argmax(stats[1:, cv2.CC_STAT_AREA]))


def palpebral_band(mask, frac):
    h = mask.shape[0]
    has = mask.any(axis=0)
    top = mask.argmax(axis=0)
    bottom = h - 1 - mask[::-1].argmax(axis=0)
    cut = np.where(has, bottom - frac * (bottom - top), h)
    return mask & (np.arange(h)[:, None] >= cut[None, :])


def segment_conjunctiva(rgb_crop, band=PALPEBRAL_BAND):
    """Reddest region (CIELAB a*, Otsu), cleaned, lowest band kept."""
    H, W = rgb_crop.shape[:2]
    s = SEG_MAX_SIDE / max(H, W)
    small = cv2.resize(rgb_crop, (max(1, round(W * s)), max(1, round(H * s))), interpolation=cv2.INTER_AREA) if s < 1 else rgb_crop
    a = cv2.GaussianBlur(redness(small), (5, 5), 0)
    _, m = cv2.threshold(a, 0, 1, cv2.THRESH_BINARY + cv2.THRESH_OTSU)
    m = largest_component(cv2.morphologyEx(m, cv2.MORPH_OPEN, _OPEN)).astype(np.uint8)
    m = cv2.morphologyEx(m, cv2.MORPH_CLOSE, _CLOSE).astype(bool)
    if small is not rgb_crop:
        m = cv2.resize(m.astype(np.uint8), (W, H), interpolation=cv2.INTER_NEAREST).astype(bool)
    return largest_component(palpebral_band(m, band)) if band else m


def cutout(rgb_crop, mask):
    return np.dstack([rgb_crop, (mask * 255).astype(np.uint8)])


def check_quality(rgb_crop, mask=None):
    """Problem codes; empty list = usable."""
    problems = []
    h, w = rgb_crop.shape[:2]
    if min(h, w) < MIN_BOX_SIDE:
        problems.append("box_too_small")
    if cv2.cvtColor(rgb_crop, cv2.COLOR_RGB2HSV)[..., 2].mean() < DARK_V:
        problems.append("too_dark")
    if (rgb_crop >= 250).all(axis=2).mean() > BRIGHT_SATURATED:
        problems.append("too_bright")
    gray = cv2.cvtColor(rgb_crop, cv2.COLOR_RGB2GRAY)
    f = QUALITY_SIDE / max(h, w)
    if f < 1:
        gray = cv2.resize(gray, None, fx=f, fy=f, interpolation=cv2.INTER_AREA)
    if cv2.Laplacian(gray, cv2.CV_64F).var() < BLUR_LAPLACIAN:
        problems.append("blurry")
    if mask is not None:
        if mask.mean() < MIN_MASK_SHARE:
            problems.append("no_conjunctiva")
        elif redness(rgb_crop)[mask].mean() < MIN_MEAN_A:
            problems.append("not_red_tissue")
    return problems
