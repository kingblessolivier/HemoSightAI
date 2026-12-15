"""Run: .venv/Scripts/python scripts/eval_segmentation.py

Segmentation + quality-check evaluation on Eyes-defy-anemia (hand palpebral masks).

Simulates a worker's box (hand-mask bounding box + 15% margin) and compares the app's
segmentation with the hand mask. Also measures the blur statistic on sharp and
artificially blurred copies to calibrate BLUR_LAPLACIAN.
"""
import sys, time
from pathlib import Path
ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / 'src'))
import numpy as np, pandas as pd, cv2
from hemosight import data, paths, segment as S
eyes = pd.read_csv(paths.DATA_PROCESSED / 'eyes_defy.csv'); eyes = eyes[eyes.usable]
def lap400(rgb):
    g = cv2.cvtColor(rgb, cv2.COLOR_RGB2GRAY); f = S.QUALITY_SIDE / max(g.shape)
    if f < 1: g = cv2.resize(g, None, fx=f, fy=f, interpolation=cv2.INTER_AREA)
    return cv2.Laplacian(g, cv2.CV_64F).var()
iou = lambda a, b: (a & b).sum() / max((a | b).sum(), 1)
rows = []
for _, r in eyes.iterrows():
    rgb, m = data.load_eyes_defy_pair(paths.EYES_DEFY_RAW, r.photo, r.palpebral_mask)
    ys, xs = np.where(m); y0, y1, x0, x1 = ys.min(), ys.max(), xs.min(), xs.max()
    py, px = int(0.15 * (y1 - y0)), int(0.15 * (x1 - x0))
    y0, x0 = max(0, y0 - py), max(0, x0 - px); y1, x1 = min(rgb.shape[0], y1 + py), min(rgb.shape[1], x1 + px)
    crop, gt = np.ascontiguousarray(rgb[y0:y1, x0:x1]), m[y0:y1, x0:x1]
    t = time.time(); full = S.segment_conjunctiva(crop, band=None); dt = time.time() - t  # band applied below
    pm = S.largest_component(S.palpebral_band(full, S.PALPEBRAL_BAND))
    sig = max(crop.shape[:2]) / 400 * 3            # blur equal to sigma 3 px at 400 px
    blurred = cv2.GaussianBlur(crop, (0, 0), sig)
    rows.append(dict(pid=r.patient_id, country=r.country, iou_full=iou(full, gt), iou=iou(pm, gt), sec=dt,
                     d_mean_rgb=float(np.abs(crop[gt].mean(0) - crop[pm].mean(0)).mean()) if pm.any() else np.nan,
                     d_mean_rgb_full=float(np.abs(crop[gt].mean(0) - crop[full].mean(0)).mean()),
                     problems=','.join(S.check_quality(crop, pm)), lap=lap400(crop), lap_blurred=lap400(blurred),
                     problems_blurred=','.join(S.check_quality(blurred)), share=pm.mean(),
                     a_mask=float(S.redness(crop)[pm].mean()) if pm.any() else np.nan))
df = pd.DataFrame(rows); df.to_csv(paths.REPORTS / '04_segmentation_eval.csv', index=False)
print(df.drop(columns=['pid', 'country', 'problems', 'problems_blurred']).describe().round(3).to_string())
print('IoU>=0.5 band:', (df.iou >= .5).mean().round(3), ' full:', (df.iou_full >= .5).mean().round(3))
print('flagged sharp:', df.problems.value_counts().to_dict())
print('blurred copies flagged blurry:', df.problems_blurred.str.contains('blurry').mean().round(3))
print(df.groupby('country')[['iou', 'd_mean_rgb', 'lap']].median().round(3).to_string())
