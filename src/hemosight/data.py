import hashlib

import numpy as np
import pandas as pd
from PIL import Image

from .paths import RAW

AGE_GROUPS = [0, 12, 24, 36, 48, 60]
AGE_LABELS = ["6-12m", "24m", "36m", "48m", "60m"]


def load_sheet() -> pd.DataFrame:
    df = pd.read_csv(RAW / "Anemia_Data_Collection_Sheet.csv")
    df.columns = ["image_id", "hb", "severity", "age_months", "sex", "remark", "hospital", "town", "district", "region"]
    for c in df.select_dtypes("object"):
        df[c] = df[c].str.strip()
    df["label"] = (df.hb < 11).astype(int)
    df["folder"] = np.where(df.label == 1, "Anemic", "Non-Anemic")
    df["file"] = df.folder + "/" + df.image_id + ".png"
    df["age_group"] = pd.cut(df.age_months, AGE_GROUPS, labels=AGE_LABELS).astype(str)
    return df


def load_rgba(file: str) -> np.ndarray:
    return np.asarray(Image.open(RAW / file).convert("RGBA"))


def mask(rgba: np.ndarray) -> np.ndarray:
    return (rgba[..., 3] > 0) & ~(rgba[..., :3] > 245).all(axis=2)


def photo_hash(rgba: np.ndarray) -> str:
    """Same value for all 8 rotations/flips."""
    views = [np.rot90(rgba, k) for k in range(4)]
    views += [np.fliplr(v) for v in views]
    return min(hashlib.md5(np.ascontiguousarray(v).tobytes()).hexdigest() for v in views)


def thumbnail(rgba: np.ndarray, size=(64, 16)) -> np.ndarray:
    """Conjunctiva on black, long side horizontal, 4 flips: (4, 16, 64, 3)."""
    m = mask(rgba)
    ys, xs = np.where(m)
    crop = rgba[ys.min():ys.max() + 1, xs.min():xs.max() + 1, :3].copy()
    crop[~m[ys.min():ys.max() + 1, xs.min():xs.max() + 1]] = 0
    if crop.shape[0] > crop.shape[1]:
        crop = np.rot90(crop)
    t = np.asarray(Image.fromarray(np.ascontiguousarray(crop)).resize(size, Image.BILINEAR), np.float32)
    return np.stack([t, t[::-1], t[:, ::-1], t[::-1, ::-1]])


def pairwise_distance(thumbs: np.ndarray) -> np.ndarray:
    """Mean absolute colour difference (0-255) between photos, best of 4 flips."""
    n = len(thumbs)
    base = thumbs[:, 0].reshape(n, -1)
    out = np.full((n, n), np.inf, np.float32)
    for k in range(4):
        other = thumbs[:, k].reshape(n, -1)
        for i in range(n):
            out[i] = np.minimum(out[i], np.abs(other - base[i]).mean(axis=1))
    out = np.minimum(out, out.T)
    np.fill_diagonal(out, np.inf)
    return out
