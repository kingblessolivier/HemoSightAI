"""Cut the conjunctiva out of a health worker's crop box, and check photo quality.

The model was trained on cut-outs (conjunctiva only, background removed). In the app
the health worker draws a box around the inner lower eyelid on an ordinary photo
(decision D5). This module turns that box into a cut-out the model can read:

1. Work on a copy at most SEG_MAX_SIDE pixels on its long side (speed).
2. Redness map: the a* channel of CIELAB (green-red axis), smoothed with a 5 x 5
   Gaussian. The conjunctiva is the reddest tissue in the box; skin, eyelashes and the
   white of the eye are less red.
3. Otsu's threshold on the redness map: pixels above it are conjunctiva.
4. Clean up: morphological opening (5 x 5 ellipse), keep the largest connected region
   (8-connectivity), closing (9 x 9 ellipse). Scale the mask back to the crop size.
5. Keep only the palpebral band: the lower part of the red region, next to the lid
   margin. Steps 1-4 find the whole exposed conjunctiva (palpebral plus forniceal);
   the training cut-outs show only the palpebral strip, so each image column keeps the
   lowest PALPEBRAL_BAND share of its red pixels (D16), and the largest connected
   piece of that band is kept.

An earlier version refined step 3 with GrabCut. On 215 Eyes-defy photos the plain
threshold matched the hand masks better (median IoU 0.51 vs 0.44) and took 10 ms
instead of about 900 ms, and it needs no OpenCV, so the same steps run inside the
offline phone app (Dart port: mobile/lib/core/pipeline/segment.dart). Decision D17.

Quality checks (check_quality) return a list of problems in plain words so the app can
ask for a retake: too dark, too bright, blurry, box too small, no conjunctiva found.
"""
from __future__ import annotations

import cv2
import numpy as np

# Thresholds for the quality checks. Calibrated on Eyes-defy-anemia photos
# (see docs/04_api.md, "Quality checks").
MIN_BOX_SIDE = 60          # pixels; smaller crops carry too little detail
DARK_V = 45                # mean HSV value (0-255) below this: too dark
BRIGHT_SATURATED = 0.25    # share of pixels at >= 250 in all channels: over-exposed
BLUR_LAPLACIAN = 5.0       # variance of the Laplacian (on a copy at most QUALITY_SIDE px) below this: blurry
QUALITY_SIDE = 400         # quality checks that depend on resolution run at this size
MIN_MASK_SHARE = 0.04      # conjunctiva must cover at least 4% of the box
MIN_MEAN_A = 140           # mean a* (OpenCV scale, 128 = neutral) of the mask; below: not red tissue


def redness(rgb: np.ndarray) -> np.ndarray:
    """a* channel of CIELAB as uint8 (OpenCV scale: 128 = neutral, higher = redder)."""
    return cv2.cvtColor(rgb, cv2.COLOR_RGB2LAB)[..., 1]


SEG_MAX_SIDE = 400    # segmentation runs on a copy at most this large; the mask is scaled back
PALPEBRAL_BAND = 0.5  # share of each column's red pixels kept, counted up from the lid margin
_OPEN = cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (5, 5))
_CLOSE = cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (9, 9))


def segment_conjunctiva(rgb_crop: np.ndarray, band: float | None = PALPEBRAL_BAND) -> np.ndarray:
    """Boolean mask of conjunctiva pixels inside a crop (H, W, 3 uint8 RGB).

    band: share of the red region kept from the lid margin up (None = whole region).
    """
    H, W = rgb_crop.shape[:2]
    s = SEG_MAX_SIDE / max(H, W)
    small = rgb_crop
    if s < 1:
        small = cv2.resize(rgb_crop, (max(1, round(W * s)), max(1, round(H * s))), interpolation=cv2.INTER_AREA)
    m = _segment(small)
    if small is not rgb_crop:
        m = cv2.resize(m.astype(np.uint8), (W, H), interpolation=cv2.INTER_NEAREST).astype(bool)
    return largest_component(palpebral_band(m, band)) if band else m


def palpebral_band(mask: np.ndarray, frac: float) -> np.ndarray:
    """Keep, in each column, the lowest `frac` of the span between the top and bottom mask pixel.

    The photo is upright (lower lid pulled down), so the lid margin is at the bottom of
    the red region and the palpebral conjunctiva lies just above it.
    """
    h = mask.shape[0]
    has = mask.any(axis=0)
    top = mask.argmax(axis=0)
    bottom = h - 1 - mask[::-1].argmax(axis=0)
    cut = np.where(has, bottom - frac * (bottom - top), h)
    return mask & (np.arange(h)[:, None] >= cut[None, :])


def largest_component(mask: np.ndarray) -> np.ndarray:
    """Keep the largest 8-connected region. Applied again after the band: a column that only
    holds a sliver of the red region near the top of the box would otherwise stay in the
    band and stretch the cut-out's bounding box (found by the Dart parity test, D17)."""
    n, lab, stats, _ = cv2.connectedComponentsWithStats(mask.astype(np.uint8), connectivity=8)
    if n <= 2:
        return mask.astype(bool)
    return lab == 1 + int(np.argmax(stats[1:, cv2.CC_STAT_AREA]))


def _segment(rgb: np.ndarray) -> np.ndarray:
    a = cv2.GaussianBlur(redness(rgb), (5, 5), 0)
    _, m = cv2.threshold(a, 0, 1, cv2.THRESH_BINARY + cv2.THRESH_OTSU)
    m = cv2.morphologyEx(m, cv2.MORPH_OPEN, _OPEN)
    n, lab, stats, _ = cv2.connectedComponentsWithStats(m, connectivity=8)
    if n > 1:
        m = (lab == 1 + int(np.argmax(stats[1:, cv2.CC_STAT_AREA]))).astype(np.uint8)
    m = cv2.morphologyEx(m, cv2.MORPH_CLOSE, _CLOSE)
    return m.astype(bool)


def cutout(rgb_crop: np.ndarray, mask: np.ndarray) -> np.ndarray:
    """RGBA cut-out in the same format as the training data (transparent background)."""
    alpha = (mask * 255).astype(np.uint8)
    return np.dstack([rgb_crop, alpha])


def check_quality(rgb_crop: np.ndarray, mask: np.ndarray | None = None) -> list[str]:
    """Return problem codes; an empty list means the photo is usable.

    Codes: box_too_small, too_dark, too_bright, blurry, no_conjunctiva, not_red_tissue.
    """
    problems = []
    h, w = rgb_crop.shape[:2]
    if min(h, w) < MIN_BOX_SIDE:
        problems.append("box_too_small")
    hsv = cv2.cvtColor(rgb_crop, cv2.COLOR_RGB2HSV)
    if hsv[..., 2].mean() < DARK_V:
        problems.append("too_dark")
    if (rgb_crop >= 250).all(axis=2).mean() > BRIGHT_SATURATED:
        problems.append("too_bright")
    gray = cv2.cvtColor(rgb_crop, cv2.COLOR_RGB2GRAY)
    f = QUALITY_SIDE / max(h, w)
    if f < 1:  # Laplacian variance falls as resolution rises; measure at a fixed size
        gray = cv2.resize(gray, None, fx=f, fy=f, interpolation=cv2.INTER_AREA)
    if cv2.Laplacian(gray, cv2.CV_64F).var() < BLUR_LAPLACIAN:
        problems.append("blurry")
    if mask is not None:
        if mask.mean() < MIN_MASK_SHARE:
            problems.append("no_conjunctiva")
        elif redness(rgb_crop)[mask].mean() < MIN_MEAN_A:
            problems.append("not_red_tissue")
    return problems
