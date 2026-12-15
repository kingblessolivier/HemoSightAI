"""Builds the app's logo files from the two master images in branding/.

branding/hemosight_app_icon.png       white eye + coral lid on a blue gradient (square)
branding/hemosight_logo_wordmark.png  colour eye + "HemoSight" on white

Outputs:
  mobile/assets/brand/symbol_white.png   white/coral eye on transparent (for dark/brand surfaces)
  mobile/assets/brand/symbol_color.png   navy/blue/coral eye on transparent (for light surfaces)
  mobile/assets/brand/wordmark.png       full colour lock-up on transparent
  android res: adaptive launcher icon (background, foreground, monochrome), legacy icons,
               and the splash symbol.

Colours are separated from the background by projecting each pixel onto the line between
the local background colour and the nearest logo colour, which gives clean anti-aliased
alpha instead of a hard cut-out.

Run:  .venv/Scripts/python.exe scripts/make_brand_assets.py
"""
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[1]
BRAND = ROOT / "branding"
ASSETS = ROOT / "mobile" / "assets" / "brand"
RES = ROOT / "mobile" / "android" / "app" / "src" / "main" / "res"

DENSITIES = {"mdpi": 1, "hdpi": 1.5, "xhdpi": 2, "xxhdpi": 3, "xxxhdpi": 4}


def unmix(rgb: np.ndarray, bg: np.ndarray, palette: list[tuple[int, int, int]]) -> np.ndarray:
    """rgb, bg: HxWx3 float. Returns HxWx4 uint8 RGBA with the nearest palette colour."""
    best_a = np.zeros(rgb.shape[:2])
    best_res = np.full(rgb.shape[:2], np.inf)
    best_c = np.zeros_like(rgb)
    d = bg - rgb
    for c in palette:
        v = bg - np.array(c, float)
        a = (d * v).sum(-1) / np.maximum((v * v).sum(-1), 1e-6)
        a = np.clip(a, 0, 1)
        res = np.linalg.norm(d - a[..., None] * v, axis=-1)
        take = res < best_res
        best_res[take], best_a[take] = res[take], a[take]
        best_c[take] = c
    # Remove background noise (JPEG-like grain in the masters) and stretch the rest.
    a = np.clip((best_a - 0.08) / 0.9, 0, 1)
    return np.dstack([best_c, a * 255]).round().astype(np.uint8)


def trim(im: Image.Image, pad: int = 4) -> Image.Image:
    l, t, r, b = im.getchannel("A").point(lambda v: 255 if v > 8 else 0).getbbox()
    return im.crop((max(l - pad, 0), max(t - pad, 0), min(r + pad, im.width), min(b + pad, im.height)))


def plane_fit(rgb: np.ndarray, mask: np.ndarray) -> np.ndarray:
    """Least-squares plane per channel over the masked (background) pixels."""
    h, w, _ = rgb.shape
    ys, xs = np.nonzero(mask)
    A = np.c_[xs, ys, np.ones_like(xs)].astype(float)
    yy, xx = np.mgrid[0:h, 0:w]
    out = np.zeros_like(rgb)
    for ch in range(3):
        coef, *_ = np.linalg.lstsq(A, rgb[ys, xs, ch], rcond=None)
        out[..., ch] = coef[0] * xx + coef[1] * yy + coef[2]
    return out


def place(symbol: Image.Image, canvas: int, width_frac: float) -> Image.Image:
    w = round(canvas * width_frac)
    h = round(symbol.height * w / symbol.width)
    s = symbol.resize((w, h), Image.LANCZOS)
    out = Image.new("RGBA", (canvas, canvas), (0, 0, 0, 0))
    out.alpha_composite(s, ((canvas - w) // 2, (canvas - h) // 2))
    return out


def gradient(size: int, a: tuple, b: tuple) -> Image.Image:
    t = np.add.outer(np.arange(size), np.arange(size)) / (2 * (size - 1))
    g = np.array(a, float) * (1 - t[..., None]) + np.array(b, float) * t[..., None]
    return Image.fromarray(g.round().astype(np.uint8), "RGB").convert("RGBA")


def main() -> None:
    ASSETS.mkdir(parents=True, exist_ok=True)

    # --- symbol from the app icon (white + coral on a gradient) ---------------------------
    icon = np.asarray(Image.open(BRAND / "hemosight_app_icon.png").convert("RGB")).astype(float)
    bg = plane_fit(icon, icon[..., 0] < 60)
    corner = lambda y, x: tuple(int(v) for v in np.clip(bg[y, x], 0, 255).round())
    grad_tl, grad_br = corner(0, 0), corner(-1, -1)
    white_sym = trim(Image.fromarray(unmix(icon, bg, [(255, 255, 255), (248, 72, 87)]), "RGBA"))
    white_sym.save(ASSETS / "symbol_white.png", optimize=True)

    # --- colour lock-up and colour symbol from the wordmark (on white) --------------------
    wm = np.asarray(Image.open(BRAND / "hemosight_logo_wordmark.png").convert("RGB")).astype(float)
    wbg = np.full_like(wm, 254.0)
    navy, blue, coral = (8, 27, 73), (37, 76, 239), (226, 78, 97)
    wordmark = trim(Image.fromarray(unmix(wm, wbg, [navy, blue, coral]), "RGBA"))
    wordmark.save(ASSETS / "wordmark.png", optimize=True)
    eye_cols = np.nonzero((wm[:, :720].min(2) < 230).any(0))[0]
    color_sym = trim(Image.fromarray(unmix(wm[:, : eye_cols.max() + 6], wbg[:, : eye_cols.max() + 6], [navy, blue, coral]), "RGBA"))
    color_sym.save(ASSETS / "symbol_color.png", optimize=True)

    # --- Android launcher icon ------------------------------------------------------------
    # Adaptive icon: 108dp layers; the symbol must stay inside the 66dp safe circle.
    for name, k in DENSITIES.items():
        d = RES / f"mipmap-{name}"
        d.mkdir(parents=True, exist_ok=True)
        n = round(108 * k)
        gradient(n, grad_tl, grad_br).save(d / "ic_launcher_background.png", optimize=True)
        fg = place(white_sym, n, 0.56)
        fg.save(d / "ic_launcher_foreground.png", optimize=True)
        mono = Image.new("RGBA", fg.size, (255, 255, 255, 0))
        mono.putalpha(fg.getchannel("A"))
        mono.save(d / "ic_launcher_monochrome.png", optimize=True)

        # Legacy (pre-Android 8) icon: rounded square, 48dp.
        m = round(48 * k)
        big = 4 * m
        tile = gradient(big, grad_tl, grad_br)
        tile.alpha_composite(place(white_sym, big, 0.70))
        mask = Image.new("L", (big, big), 0)
        ImageDraw.Draw(mask).rounded_rectangle((0, 0, big - 1, big - 1), radius=big * 0.22, fill=255)
        tile.putalpha(mask)
        tile.resize((m, m), Image.LANCZOS).save(d / "ic_launcher.png", optimize=True)

        # Splash symbol: Android 12 icon canvas is 288dp with the visible area a 192dp circle.
        sd = RES / f"drawable-{name}"
        sd.mkdir(parents=True, exist_ok=True)
        place(white_sym, round(288 * k), 0.58).save(sd / "splash_symbol.png", optimize=True)

    any_dpi = RES / "mipmap-anydpi-v26"
    any_dpi.mkdir(exist_ok=True)
    (any_dpi / "ic_launcher.xml").write_text(
        '<?xml version="1.0" encoding="utf-8"?>\n'
        '<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">\n'
        '    <background android:drawable="@mipmap/ic_launcher_background" />\n'
        '    <foreground android:drawable="@mipmap/ic_launcher_foreground" />\n'
        '    <monochrome android:drawable="@mipmap/ic_launcher_monochrome" />\n'
        "</adaptive-icon>\n",
        encoding="utf-8",
    )
    print("gradient", grad_tl, grad_br)
    print("symbol_white", white_sym.size, "symbol_color", color_sym.size, "wordmark", wordmark.size)


if __name__ == "__main__":
    main()
