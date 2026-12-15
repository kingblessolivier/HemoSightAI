"""Loading, indexing and de-duplicating the HemoSight datasets.

The raw folders in data/raw/ are never modified. Everything here reads from them and
returns tables (pandas DataFrames) that the notebooks save to data/processed/.
"""
from __future__ import annotations

import hashlib
import io
import re
import struct
from pathlib import Path

import numpy as np
import pandas as pd
from PIL import Image

# --------------------------------------------------------------------------------------
# Robust image loading
# --------------------------------------------------------------------------------------

def _strip_png_chunk(data: bytes, chunk: bytes) -> bytes:
    """Return PNG bytes without the named chunk (e.g. b'iCCP')."""
    out, i = bytearray(data[:8]), 8
    while i < len(data):
        n, kind = struct.unpack(">I4s", data[i:i + 8])
        block = data[i:i + 12 + n]
        i += 12 + n
        if kind != chunk:
            out += block
    return bytes(out)


def load_rgba(path: str | Path) -> np.ndarray:
    """Load any image as an RGBA uint8 array (H, W, 4).

    187 Eyes-defy-anemia mask PNGs carry an iCCP colour-profile chunk with a bad CRC.
    Pillow refuses those files; the pixel data itself is fine. We retry without that
    chunk. See docs/01_data_quality_log.md, finding E2.
    """
    data = Path(path).read_bytes()
    try:
        im = Image.open(io.BytesIO(data))
        im.load()
    except Exception:
        im = Image.open(io.BytesIO(_strip_png_chunk(data, b"iCCP")))
        im.load()
    return np.asarray(im.convert("RGBA"))


def conjunctiva_mask(rgba: np.ndarray) -> np.ndarray:
    """Boolean mask of conjunctiva pixels in a cut-out image.

    Two background styles exist: transparent (alpha = 0), and opaque white (30 Italy
    masks in Eyes-defy-anemia). A pixel is conjunctiva when it is not transparent and
    not near-white.
    """
    alpha = rgba[..., 3] > 0
    white = (rgba[..., :3] > 245).all(axis=2)
    return alpha & ~white


def mean_rgb(rgba: np.ndarray) -> tuple[float, float, float]:
    """Mean R, G, B over conjunctiva pixels only (background ignored)."""
    m = conjunctiva_mask(rgba)
    if not m.any():
        return (float("nan"),) * 3
    px = rgba[..., :3][m].astype(np.float64)
    return tuple(px.mean(axis=0))


# --------------------------------------------------------------------------------------
# Duplicate detection
# --------------------------------------------------------------------------------------

def orientation_invariant_md5(rgba: np.ndarray) -> str:
    """Hash that is identical for an image and any of its 90-degree rotations or flips.

    The Ghana release copies each photo up to 12 times as rotations/flips. Taking the
    smallest MD5 over the 8 orientations gives one key per original photo.
    """
    keys = []
    for k in range(4):
        r = np.rot90(rgba, k)
        for v in (r, np.fliplr(r)):
            keys.append(hashlib.md5(np.ascontiguousarray(v).tobytes()).hexdigest())
    return min(keys)


def aligned_thumbnail(rgba: np.ndarray, size: tuple[int, int] = (64, 16)) -> np.ndarray:
    """Small RGB thumbnail of the conjunctiva in a standard orientation, for near-duplicate search.

    Crop to the conjunctiva bounding box, set background to black, turn so the long side
    is horizontal, resize to 64 x 16. Returns 4 variants (as is, vertical flip, horizontal
    flip, both), shape (4, 16, 64, 3), so mirrored copies can be matched too.

    Perceptual hashes (dHash) do not work on this dataset: every cut-out is a similar
    crescent on an empty background, so unrelated photos get near-identical hashes
    (see docs/01_data_quality_log.md, finding G4).
    """
    m = conjunctiva_mask(rgba)
    ys, xs = np.where(m)
    crop = rgba[ys.min():ys.max() + 1, xs.min():xs.max() + 1].astype(np.float32)
    rgb = crop[..., :3] * (crop[..., 3:4] > 0)
    if rgb.shape[0] > rgb.shape[1]:
        rgb = np.rot90(rgb)
    a = np.asarray(Image.fromarray(np.ascontiguousarray(rgb).astype(np.uint8)).resize(size, Image.BILINEAR), np.float32)
    return np.stack([a, a[::-1], a[:, ::-1], a[::-1, ::-1]])


def pairwise_min_mad(thumbs: np.ndarray) -> np.ndarray:
    """Matrix of colour differences between photos (mean absolute difference, 0-255 scale).

    thumbs: (N, 4, 16, 64, 3) from aligned_thumbnail. Entry [i, j] is the smallest mean
    absolute pixel difference between photo i and any flip of photo j. Symmetric; the
    diagonal is set to +inf.
    """
    n = len(thumbs)
    base = thumbs[:, 0].reshape(n, -1)
    out = np.full((n, n), np.inf, dtype=np.float32)
    for k in range(4):
        other = thumbs[:, k].reshape(n, -1)
        for i in range(n):
            out[i] = np.minimum(out[i], np.abs(other - base[i]).mean(axis=1))
    out = np.minimum(out, out.T)
    np.fill_diagonal(out, np.inf)
    return out


# --------------------------------------------------------------------------------------
# Ghana conjunctiva dataset (Mendeley nt7r8hv2pz)
# --------------------------------------------------------------------------------------

_COPY_SUFFIX = re.compile(r"( \(\d+\))?( - Copy)?(-[A-Za-z0-9]{6})?(\.png)+$", re.IGNORECASE)


def ghana_base_id(filename: str) -> str:
    """'Anemic-001 (7).png' -> 'Anemic-001'. Strips copy numbers, '- Copy' and double extensions."""
    return _COPY_SUFFIX.sub("", filename)


def ghana_subset(filename: str) -> str:
    """Name prefix, which marks a sub-collection inside the release (e.g. 'Anemic-Conj')."""
    for p in ("Anemic-Conj-N", "Anemic-Conj", "Non-anemic-Con", "Non-Anemic", "Anemic"):
        if filename.startswith(p + "-"):
            return p
    return "unknown"


def ghana_label(filename: str) -> int:
    """1 = anemic, 0 = not anemic, from the file name (the only label in this release)."""
    return 1 if filename.lower().startswith("anemic") else 0


def index_ghana(raw_dir: Path) -> pd.DataFrame:
    """One row per file in the Ghana release, with label, size, hashes and mean colour."""
    rows = []
    for p in sorted(raw_dir.glob("*.png")):
        rgba = load_rgba(p)
        m = conjunctiva_mask(rgba)
        r, g, b = mean_rgb(rgba)
        rows.append(
            dict(
                file=p.name,
                base_id=ghana_base_id(p.name),
                subset=ghana_subset(p.name),
                label=ghana_label(p.name),
                width=rgba.shape[1],
                height=rgba.shape[0],
                conj_pixels=int(m.sum()),
                conj_share=float(m.mean()),
                mean_r=r,
                mean_g=g,
                mean_b=b,
                file_md5=hashlib.md5(p.read_bytes()).hexdigest(),
                photo_key=orientation_invariant_md5(rgba),
            )
        )
    return pd.DataFrame(rows)


# --------------------------------------------------------------------------------------
# Eyes-defy-anemia (IEEE DataPort / Kaggle mirror)
# --------------------------------------------------------------------------------------

def _parse_hb(v) -> float:
    """Hb values: numbers, decimal-comma strings ('15,1'), or '_' for missing."""
    if isinstance(v, (int, float)) and not pd.isna(v):
        return float(v)
    try:
        return float(str(v).strip().replace(",", "."))
    except ValueError:
        return float("nan")


def who_adult_anemic(hb: float, sex: str) -> float:
    """WHO adult cut-offs: women < 12.0 g/dL, men < 13.0 g/dL (all Eyes-defy patients are 19+)."""
    if pd.isna(hb):
        return float("nan")
    return float(hb < (12.0 if sex == "F" else 13.0))


def load_eyes_defy_pair(raw_dir: Path, photo: str, mask: str, max_side: int = 1600) -> tuple[np.ndarray, np.ndarray]:
    """Photo (RGB) and palpebral mask (bool), aligned and shrunk to at most `max_side` pixels.

    The masks are stored smaller than the photos (e.g. 800 x 1067 vs 2988 x 3984) and some
    photos carry an EXIF rotation the masks do not follow. We read the photo with and without
    EXIF rotation and keep the one whose aspect ratio matches the mask.
    """
    import cv2

    m = conjunctiva_mask(load_rgba(raw_dir / mask))
    img = None
    for flag in (cv2.IMREAD_COLOR, cv2.IMREAD_COLOR | cv2.IMREAD_IGNORE_ORIENTATION):
        im = cv2.imread(str(raw_dir / photo), flag)
        if im is not None and abs(im.shape[0] / im.shape[1] - m.shape[0] / m.shape[1]) < 0.02:
            img = cv2.cvtColor(im, cv2.COLOR_BGR2RGB)
            break
    if img is None:
        raise ValueError(f"photo and mask do not match: {photo}")
    s = min(1.0, max_side / max(img.shape[:2]))
    size = (round(img.shape[1] * s), round(img.shape[0] * s))
    img = cv2.resize(img, size, interpolation=cv2.INTER_AREA) if s < 1 else img
    m = cv2.resize(m.astype(np.uint8), (img.shape[1], img.shape[0]), interpolation=cv2.INTER_NEAREST).astype(bool)
    return img, m


def cutout_from_mask(rgb: np.ndarray, mask: np.ndarray) -> np.ndarray:
    """RGBA cut-out (transparent outside the mask), cropped to the mask's bounding box."""
    ys, xs = np.where(mask)
    y0, y1, x0, x1 = ys.min(), ys.max() + 1, xs.min(), xs.max() + 1
    alpha = (mask[y0:y1, x0:x1] * 255).astype(np.uint8)
    return np.dstack([rgb[y0:y1, x0:x1], alpha])


def index_eyes_defy(raw_dir: Path) -> pd.DataFrame:
    """One row per patient: photo, palpebral mask, Hb, sex, age, and two label versions."""
    rows = []
    for country in ("India", "Italy"):
        sheet = pd.read_excel(raw_dir / country / f"{country}.xlsx")
        for _, s in sheet.iterrows():
            folder = raw_dir / country / str(int(s["Number"]))
            jpgs = sorted(folder.glob("*.jpg"))
            pal = [f for f in folder.glob("*_palpebral.png") if "forniceal" not in f.name]
            hb = _parse_hb(s["Hgb"])
            sex = str(s["Gender"]).strip().upper()
            rows.append(
                dict(
                    patient_id=f"{country}-{int(s['Number']):03d}",
                    country=country,
                    photo=str(jpgs[0].relative_to(raw_dir)) if jpgs else None,
                    palpebral_mask=str(pal[0].relative_to(raw_dir)) if pal else None,
                    hb=hb,
                    sex=sex,
                    age=int(s["Age"]),
                    anemic_who_adult=who_adult_anemic(hb, sex),
                    anemic_hb_lt11=float(hb < 11.0) if not pd.isna(hb) else float("nan"),
                    note=None if pd.isna(s.get("Note")) else str(s.get("Note")),
                )
            )
    return pd.DataFrame(rows)
