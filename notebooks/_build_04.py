"""Builds notebooks/04_final_evaluation.ipynb."""
import nbformat as nbf
from pathlib import Path

md, code = nbf.v4.new_markdown_cell, nbf.v4.new_code_cell
cells = [
md("""# 04 · Final evaluation

This is the **only** notebook that opens the Ghana test set (decision D13). Nothing here changes a model or a threshold: all choices were fixed in notebooks 02 and 03.

1. **Test set (Ghana, 77 photos):** the main model and all baselines, at their fixed thresholds, with 95% confidence intervals.
2. **Error analysis** on the test set: by sub-collection and by image size.
3. **External test (Eyes-defy-anemia, adults, Italy and India):** results by country, sex and age group (the Ghana data has no age or sex). Hand-drawn masks vs the app's automatic segmentation.
4. **Robustness to light and camera:** the test photos with simulated changes in brightness, colour cast and JPEG compression.
5. **Speed** of the full app pipeline (the SMART objective: under 3 seconds per photo)."""),
code("""import sys, json, time, io
from pathlib import Path
ROOT = Path.cwd().parent if Path.cwd().name == 'notebooks' else Path.cwd()
sys.path.insert(0, str(ROOT / 'src'))
import numpy as np, pandas as pd, torch, matplotlib, cv2
matplotlib.use('Agg')
import matplotlib.pyplot as plt
from PIL import Image
from scipy.stats import spearmanr
from sklearn.linear_model import LogisticRegression
from sklearn.preprocessing import StandardScaler
from sklearn.pipeline import make_pipeline
from sklearn.metrics import roc_curve
from hemosight import data, paths, preprocess, models, metrics as M, train as TR, segment
from hemosight.inference import Predictor

card = json.loads((paths.MODELS / 'model_card.json').read_text())
pred = Predictor()
THR = pred.threshold
photos = pd.read_csv(paths.DATA_PROCESSED / 'ghana_photos.csv')
train = photos[photos.split == 'train'].reset_index(drop=True)
test = photos[photos.split == 'test'].reset_index(drop=True)
y_tr, y_te = train.label.values, test.label.values
print('model', card['model'], '| threshold', round(THR, 4), '| test', len(test), 'photos,', y_te.sum(), 'anemic')"""),
md("## 1. Test set: main model vs baselines"),
code("""prep = lambda df: np.stack([preprocess.prepare_conjunctiva(data.load_rgba(paths.GHANA_RAW / f)) for f in df.file])
img_tr, img_te = prep(train), prep(test)
probs, thr = {}, {}
# main model
probs['main_model'] = TR.predict_proba(pred.model, img_te, tta=True); thr['main_model'] = THR
# naive
probs['naive_always_anemic'] = np.ones(len(y_te)); thr['naive_always_anemic'] = 0.5
# colour baseline, refit exactly as in notebook 02 (train only), threshold from notebook 02
base = json.loads((paths.REPORTS / '02_baseline_metrics.json').read_text())
rgb = ['mean_r', 'mean_g', 'mean_b']
lr = make_pipeline(StandardScaler(), LogisticRegression(class_weight='balanced', max_iter=2000)).fit(train[rgb].values, y_tr)
probs['logreg_mean_rgb'] = lr.predict_proba(test[rgb].values)[:, 1]
thr['logreg_mean_rgb'] = base['val_recall80_threshold']['logreg_mean_rgb']['threshold']
# frozen CNN baseline
net = models.build_model('mobilenet_v2').eval()
emb = lambda imgs: np.concatenate([models.embed(net, torch.from_numpy(np.stack([preprocess.to_tensor_array(i) for i in imgs[k:k + 32]]))).numpy() for k in range(0, len(imgs), 32)])
cnn0 = make_pipeline(StandardScaler(), LogisticRegression(class_weight='balanced', max_iter=5000, C=0.1)).fit(emb(img_tr), y_tr)
probs['mobilenetv2_frozen_logreg'] = cnn0.predict_proba(emb(img_te))[:, 1]
thr['mobilenetv2_frozen_logreg'] = base['val_recall80_threshold']['mobilenetv2_frozen_logreg']['threshold']

rows = {n: M.binary_metrics(y_te, probs[n], thr[n]) for n in ['naive_always_anemic', 'logreg_mean_rgb', 'mobilenetv2_frozen_logreg', 'main_model']}
test_tab = M.metrics_table(rows).astype(float).round(3)
for n in ['logreg_mean_rgb', 'mobilenetv2_frozen_logreg', 'main_model']:
    for met in ('recall', 'specificity', 'f1', 'auroc'):
        lo, hi = M.bootstrap_ci(y_te, probs[n], thr[n], met); test_tab.loc[n, f'{met}_95ci'] = f'{lo:.2f}-{hi:.2f}'
test_tab"""),
code("""fig, ax = plt.subplots(1, 2, figsize=(11, 4.2))
for n in ['logreg_mean_rgb', 'mobilenetv2_frozen_logreg', 'main_model']:
    fpr, tpr, _ = roc_curve(y_te, probs[n]); ax[0].plot(fpr, tpr, label=f"{n} (AUROC {rows[n]['auroc']:.2f})")
    r = rows[n]; ax[0].plot(1 - r['specificity'], r['recall'], 'o', ms=5)
ax[0].plot([0, 1], [0, 1], 'k--', lw=0.8); ax[0].axhline(0.8, color='grey', ls=':', lw=0.7)
ax[0].set_xlabel('false alarm rate (1 - specificity)'); ax[0].set_ylabel('recall (anemic caught)'); ax[0].legend(fontsize=7); ax[0].set_title('Ghana test set (dots = chosen thresholds)')
r = rows['main_model']; cm = np.array([[r['tn'], r['fp']], [r['fn'], r['tp']]])
ax[1].imshow(cm, cmap='Blues')
for (i, j), v in np.ndenumerate(cm): ax[1].text(j, i, v, ha='center', va='center', fontsize=14)
ax[1].set_xticks([0, 1], ['predicted not anemic', 'predicted anemic']); ax[1].set_yticks([0, 1], ['truly not anemic', 'truly anemic'])
ax[1].set_title(f'main model, threshold {THR:.3f}')
plt.tight_layout(); plt.savefig(paths.FIGURES / '04_test_results.png', dpi=120); plt.close(); print('saved')"""),
md("## 2. Error analysis on the test set"),
code("""test['p'] = probs['main_model']; test['pred'] = (test.p >= THR).astype(int)
test['outcome'] = np.select([(test.label == 1) & (test.pred == 1), (test.label == 1) & (test.pred == 0), (test.label == 0) & (test.pred == 1)], ['TP', 'FN (missed)', 'FP (false alarm)'], 'TN')
test['subset_main'] = test.subset.str.split(';').str[0]
test['lum'] = 0.299 * test.mean_r + 0.587 * test.mean_g + 0.114 * test.mean_b
test['brightness'] = pd.qcut(test.lum, 3, labels=['dark', 'medium', 'bright'])
err = pd.concat({'by sub-collection': pd.crosstab(test.subset_main, test.outcome), 'by brightness': pd.crosstab(test.brightness, test.outcome),
                 'by size': pd.crosstab(test.small.map({True: '< 2000 px', False: '>= 2000 px'}), test.outcome)})
err"""),
code("""miss = test[test.outcome.str.startswith('F')].sort_values('p')
fig, ax = plt.subplots(2, 6, figsize=(12, 3.6))
for a, (_, r) in zip(ax.flat, pd.concat([miss[miss.label == 1].head(6), miss[miss.label == 0].tail(6)]).iterrows()):
    im = data.load_rgba(paths.GHANA_RAW / r.file).copy(); im[im[..., 3] == 0] = [235, 235, 235, 255]
    a.imshow(im); a.set_title(f"{r.outcome.split()[0]} p={r.p:.2f}", fontsize=7)
for a in ax.flat: a.axis('off')
plt.suptitle('top row: anemic children missed; bottom row: false alarms', fontsize=9)
plt.tight_layout(); plt.savefig(paths.FIGURES / '04_errors.png', dpi=110); plt.close(); print('saved')"""),
md("""## 3. External test: Eyes-defy-anemia (adults, Italy and India)

These are **adults** photographed with a lens attachment and its own LED light: a different population, age group and camera. The model was never tuned on them. Labels use the WHO adult cut-offs (decision D12). Two ways of getting the cut-out:
- **Hand-drawn masks** from the dataset.
- **App pipeline:** a box around the mask with a 15% margin (what a health worker would draw), then the app's automatic segmentation (`segment.segment_conjunctiva`: redness threshold, then only the palpebral band next to the lid margin, decisions D16 and D17). This tests the code path the app really uses. Photos the app would send back for a retake are still scored here, so both columns cover all patients; the flags are counted separately."""),
code("""eyes = pd.read_csv(paths.DATA_PROCESSED / 'eyes_defy.csv'); eyes = eyes[eyes.usable].reset_index(drop=True)
p_manual, p_auto, ious, quality = [], [], [], []
t0 = time.time()
for _, r in eyes.iterrows():
    rgb, m = data.load_eyes_defy_pair(paths.EYES_DEFY_RAW, r.photo, r.palpebral_mask)
    p_manual.append(TR.predict_proba(pred.model, preprocess.prepare_conjunctiva(data.cutout_from_mask(rgb, m))[None], tta=True)[0])
    ys, xs = np.where(m); y0, y1, x0, x1 = ys.min(), ys.max(), xs.min(), xs.max()
    py, px = int(0.15 * (y1 - y0)), int(0.15 * (x1 - x0))
    y0, x0, y1, x1 = max(0, y0 - py), max(0, x0 - px), min(rgb.shape[0], y1 + py), min(rgb.shape[1], x1 + px)
    crop, gt = np.ascontiguousarray(rgb[y0:y1, x0:x1]), m[y0:y1, x0:x1]
    sm = segment.segment_conjunctiva(crop)
    ious.append((sm & gt).sum() / max((sm | gt).sum(), 1)); quality.append(','.join(segment.check_quality(crop, sm)))
    p_auto.append(TR.predict_proba(pred.model, preprocess.prepare_conjunctiva(segment.cutout(crop, sm))[None], tta=True)[0] if sm.any() else np.nan)
eyes['p_manual'], eyes['p_auto'], eyes['seg_iou'], eyes['quality'] = p_manual, p_auto, ious, quality
eyes.drop(columns=['note']).to_csv(paths.REPORTS / '04_eyes_defy_predictions.csv', index=False)
print(f'{len(eyes)} patients in {(time.time() - t0) / 60:.1f} min | segmentation IoU vs hand masks: median {np.median(ious):.2f}, '
      f'share >= 0.5: {np.mean(np.array(ious) >= 0.5):.2f}, share >= 0.7: {np.mean(np.array(ious) >= 0.7):.2f}')
print('quality flags raised on these good-quality photos:', eyes.quality.replace('', 'none').value_counts().to_dict())"""),
code("""y_e = eyes.anemic_who_adult.astype(int).values
ext = {'hand masks': M.binary_metrics(y_e, eyes.p_manual, THR), 'app segmentation': M.binary_metrics(y_e, eyes.p_auto.fillna(0), THR)}
ext_tab = M.metrics_table(ext).astype(float).round(3)
for n, col in [('hand masks', 'p_manual'), ('app segmentation', 'p_auto')]:
    lo, hi = M.bootstrap_ci(y_e, eyes[col].fillna(0).values, THR, 'auroc'); ext_tab.loc[n, 'auroc_95ci'] = f'{lo:.2f}-{hi:.2f}'
    rho, pv = spearmanr(eyes[col], eyes.hb, nan_policy='omit'); ext_tab.loc[n, 'spearman_prob_vs_hb'] = round(rho, 3); ext_tab.loc[n, 'spearman_p'] = round(pv, 4)
ext_tab"""),
code("""eyes['age_group'] = pd.cut(eyes.age, [0, 40, 60, 120], labels=['19-40', '41-60', '61+'])
groups = []
for col in ['country', 'sex', 'age_group']:
    for g, d in eyes.groupby(col, observed=True):
        r = M.binary_metrics(d.anemic_who_adult.astype(int), d.p_manual, THR)
        groups.append(dict(group=f'{col}={g}', n=r['n'], anemic=r['tp'] + r['fn'], recall=r['recall'], specificity=r['specificity'], f1=r['f1'], auroc=r['auroc']))
sub_tab = pd.DataFrame(groups).set_index('group').astype(float).round(3); sub_tab"""),
md("""## 4. Robustness to light and camera (simulated)

The real-world test asked for in the project guide (new photos in different light) needs real photos taken by the team. As a first, repeatable check we change the Ghana **test** photos in ways phones and lighting do, and see how much the predictions move. A *flip* is a photo whose label (refer / not refer) changes."""),
code("""def jpeg(im, q):
    buf = io.BytesIO(); Image.fromarray(im).save(buf, format='JPEG', quality=q); return np.asarray(Image.open(buf))
def cast(im, r, g, b):
    return np.clip(im * np.array([r, g, b]), 0, 255).astype(np.uint8)
changes = {'original': lambda im: im,
           'darker (x0.7)': lambda im: np.clip(im * 0.7, 0, 255).astype(np.uint8),
           'brighter (x1.3)': lambda im: np.clip(im * 1.3, 0, 255).astype(np.uint8),
           'warm light (indoor bulb)': lambda im: cast(im, 1.10, 1.0, 0.85),
           'cool light (shade)': lambda im: cast(im, 0.90, 1.0, 1.12),
           'JPEG quality 40': lambda im: jpeg(im, 40)}
base_pred = probs['main_model'] >= THR
rob = []
for name, f in changes.items():
    p = TR.predict_proba(pred.model, np.stack([f(im) for im in img_te]), tta=True)
    r = M.binary_metrics(y_te, p, THR)
    rob.append(dict(change=name, recall=r['recall'], specificity=r['specificity'], auroc=r['auroc'], mean_prob_shift=float(np.mean(p - probs['main_model'])), label_flips=int(((p >= THR) != base_pred).sum())))
rob_tab = pd.DataFrame(rob).set_index('change').round(3); rob_tab"""),
md("## 5. Speed of the full app pipeline"),
code("""def png_bytes(a):
    buf = io.BytesIO(); Image.fromarray(a).save(buf, format='PNG'); return buf.getvalue()
times_cut = [pred.predict_bytes(png_bytes(data.load_rgba(paths.GHANA_RAW / f))).elapsed_ms for f in test.file[:20]]
from PIL import ImageOps
times_box, ok_box = [], []
for _, r in eyes.head(20).iterrows():
    raw = (paths.EYES_DEFY_RAW / r.photo).read_bytes()
    _, m = data.load_eyes_defy_pair(paths.EYES_DEFY_RAW, r.photo, r.palpebral_mask)
    W, H = ImageOps.exif_transpose(Image.open(io.BytesIO(raw))).size   # the upright photo the app sees
    if (m.shape[0] > m.shape[1]) != (H > W):
        continue                                                     # orientation could not be matched; skip
    ys, xs = np.where(m); sy, sx = H / m.shape[0], W / m.shape[1]
    py, px = 0.15 * (ys.max() - ys.min()), 0.15 * (xs.max() - xs.min())
    box = ((xs.min() - px) * sx, (ys.min() - py) * sy, (xs.max() - xs.min() + 2 * px) * sx, (ys.max() - ys.min() + 2 * py) * sy)
    res = pred.predict_bytes(raw, box)
    times_box.append(res.elapsed_ms); ok_box.append(res.ok)
print(f'full photos timed: {len(times_box)}, scored (not sent back for retake): {sum(ok_box)}')
speed = pd.DataFrame({'ready cut-out (PNG)': pd.Series(times_cut).describe(), 'full phone photo + box': pd.Series(times_box).describe()}).round(0)
speed"""),
code("""mm = rows['main_model']
summary = {
    'Test photos (Ghana, children under 5)': f"{mm['n']} ({mm['tp'] + mm['fn']} anemic)",
    'Recall: anemic children referred': f"{mm['recall']:.0%} ({mm['tp']} of {mm['tp'] + mm['fn']}), 95% CI {test_tab.loc['main_model', 'recall_95ci']}",
    'Specificity: non-anemic children not referred': f"{mm['specificity']:.0%} ({mm['tn']} of {mm['tn'] + mm['fp']})",
    'Precision: referred children truly anemic': f"{mm['precision']:.0%}",
    'F1': f"{mm['f1']:.2f} (naive 'always anemic': {rows['naive_always_anemic']['f1']:.2f})",
    'AUROC': f"{mm['auroc']:.2f}, 95% CI {test_tab.loc['main_model', 'auroc_95ci']} (colour baseline {rows['logreg_mean_rgb']['auroc']:.2f})",
    'External test, adults Italy/India, AUROC': f"{ext['hand masks']['auroc']:.2f}",
    'Median time per photo (full phone photo + box)': f"{speed.loc['50%', 'full phone photo + box']:.0f} ms (max {speed.loc['max', 'full phone photo + box']:.0f} ms)",
}
out = dict(threshold=THR, test=test_tab.to_dict('index'), errors={f'{a}: {b}': v for (a, b), v in err.to_dict('index').items()}, external=ext_tab.to_dict('index'), external_subgroups=sub_tab.to_dict('index'),
           robustness=rob_tab.to_dict('index'), speed_ms=speed.to_dict(), app_summary=summary)
(paths.REPORTS / '04_final_metrics.json').write_text(json.dumps(out, indent=2, default=str))
summary"""),
]
nb = nbf.v4.new_notebook(cells=cells, metadata={"kernelspec": {"name": "python3", "display_name": "Python 3"}})
nbf.write(nb, Path(__file__).with_name("04_final_evaluation.ipynb"))
print("written")
