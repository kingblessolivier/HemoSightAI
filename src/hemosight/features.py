import cv2
import numpy as np

from .preprocess import eyelid_mask

NAMES = ["red_share", "green_share", "redness_mean", "redness_p10", "redness_p50", "redness_p90", "redness_spread",
         "vessel_share", "lab_a_mean", "lab_a_p75", "lab_b_mean", "lab_l_mean", "saturation_mean", "glare_share"]


def colour_features(rgba: np.ndarray) -> np.ndarray:
    """Colour and redness-pattern numbers from the eyelid pixels (glare removed)."""
    m = eyelid_mask(rgba)
    full = (rgba[..., 3] > 0).sum()
    rgb = np.ascontiguousarray(rgba[..., :3])
    px = rgb[m].astype(np.float32) + 1
    r, g, b = px.T
    red = np.log(r) - np.log(g)
    lab = cv2.cvtColor(rgb, cv2.COLOR_RGB2LAB)[m].astype(np.float32)
    sat = cv2.cvtColor(rgb, cv2.COLOR_RGB2HSV)[m][:, 1].astype(np.float32)
    p10, p50, p90 = np.percentile(red, [10, 50, 90])
    return np.array([
        (r / (r + g + b)).mean(), (g / (r + g + b)).mean(), red.mean(), p10, p50, p90, p90 - p10,
        (red > p50 + 0.15).mean(), lab[:, 1].mean(), np.percentile(lab[:, 1], 75), lab[:, 2].mean(),
        lab[:, 0].mean(), sat.mean(), 1 - m.sum() / max(full, 1)], np.float32)
