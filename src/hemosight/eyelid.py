"""Find the inner lower eyelid (palpebral conjunctiva) in an ordinary eye photo."""
import cv2
import numpy as np

SIZE = 320
MARGIN = 0.25
MIN_SHARE = 0.002
MIN_CONFIDENCE = 0.6


def letterbox(rgb, size=SIZE):
    """Fit the long side to `size`, pad bottom/right with black. Returns the square image and the scale."""
    h, w = rgb.shape[:2]
    s = size / max(h, w)
    nh, nw = max(1, round(h * s)), max(1, round(w * s))
    out = np.zeros((size, size, 3), np.uint8)
    out[:nh, :nw] = cv2.resize(rgb, (nw, nh), interpolation=cv2.INTER_AREA if s < 1 else cv2.INTER_LINEAR)
    return out, s


def unletterbox(prob, shape, s):
    h, w = shape[:2]
    nh, nw = max(1, round(h * s)), max(1, round(w * s))
    return cv2.resize(prob[:nh, :nw], (w, h), interpolation=cv2.INTER_LINEAR)


def largest(mask):
    n, lab, stats, _ = cv2.connectedComponentsWithStats(mask.astype(np.uint8), connectivity=8)
    if n <= 1:
        return mask.astype(bool)
    return lab == 1 + int(np.argmax(stats[1:, cv2.CC_STAT_AREA]))


def expand_box(mask, margin=MARGIN):
    ys, xs = np.where(mask)
    h, w = mask.shape
    y0, y1, x0, x1 = ys.min(), ys.max() + 1, xs.min(), xs.max() + 1
    my, mx = int((y1 - y0) * margin) + 8, int((x1 - x0) * margin) + 8
    return max(0, x0 - mx), max(0, y0 - my), min(w, x1 + mx), min(h, y1 + my)


def find_eyelid(rgb, run):
    """Two passes: whole photo, then a crop around what was found. `run` maps (1, SIZE, SIZE, 3) float32 -> logits.

    Returns (mask, confidence) at the photo's resolution; mask is None when nothing usable was found."""
    def prob(img):
        sq, s = letterbox(img)
        return unletterbox(1 / (1 + np.exp(-run(sq[None].astype(np.float32))[0, 0])), img.shape, s)

    m = largest(prob(rgb) > 0.5)
    if m.mean() < MIN_SHARE:
        return None, 0.0
    x0, y0, x1, y1 = expand_box(m)
    p = prob(np.ascontiguousarray(rgb[y0:y1, x0:x1]))
    m = np.zeros(rgb.shape[:2], bool)
    m[y0:y1, x0:x1] = largest(p > 0.5)
    if m.mean() < MIN_SHARE:
        return None, 0.0
    conf = float(p[m[y0:y1, x0:x1]].mean())
    return (m, conf) if conf >= MIN_CONFIDENCE else (None, conf)
