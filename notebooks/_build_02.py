"""Builds notebooks/02_baselines.ipynb. Run with .venv python, then execute with nbconvert."""
import nbformat as nbf
from pathlib import Path

md, code = nbf.v4.new_markdown_cell, nbf.v4.new_code_cell
cells = [
md("""# 02 · Baselines and first CNN

**Goal.** Set the bar every later model must beat, on the same images.

| Step | Model | Question it answers |
|---|---|---|
| Naive baseline | Always predict "anemic" | What do we get with no learning at all? |
| Simple ML baseline | Logistic regression on the mean R, G, B of the conjunctiva | Does eyelid colour alone carry a signal? |
| First CNN | MobileNetV2 pretrained on ImageNet, used as a fixed feature extractor + logistic regression | Does a CNN find more than average colour, even without fine-tuning? |

**Data.** `data/processed/ghana_photos.csv` from notebook 01. **The test set is not used here** (decision D13): models are compared with 5-fold cross-validation on the training set, and checked on the validation set. All models are scored on the test set together, once, in the final evaluation.

**Positive class = anemic.** Recall on the anemic class comes first."""),
code("""import sys, json
from pathlib import Path
ROOT = Path.cwd().parent if Path.cwd().name == 'notebooks' else Path.cwd()
sys.path.insert(0, str(ROOT / 'src'))
import numpy as np, pandas as pd, torch, matplotlib
matplotlib.use('Agg')
import matplotlib.pyplot as plt
from sklearn.linear_model import LogisticRegression
from sklearn.preprocessing import StandardScaler
from sklearn.pipeline import make_pipeline
from sklearn.model_selection import StratifiedGroupKFold
from sklearn.metrics import roc_curve
from hemosight import data, paths, preprocess, models, metrics as M

SEED = 42
torch.manual_seed(SEED); np.random.seed(SEED)
photos = pd.read_csv(paths.DATA_PROCESSED / 'ghana_photos.csv')
train = photos[photos.split == 'train'].reset_index(drop=True)
val = photos[photos.split == 'val'].reset_index(drop=True)
print('train', len(train), 'anemic', train.label.sum(), '| val', len(val), 'anemic', val.label.sum())"""),
md("""## Cross-validation set-up

5 folds on the training set, **grouped by `group_id`** (near-duplicates stay in the same fold) and stratified by label. Each model gets out-of-fold probabilities for all 356 training photos, so every photo is scored by a model that did not see it."""),
code("""cv = StratifiedGroupKFold(n_splits=5, shuffle=True, random_state=SEED)
folds = list(cv.split(train, train.label, groups=train.group_id))

def oof_probs(X, y, make_model):
    p = np.zeros(len(y))
    for tr, te in folds:
        m = make_model().fit(X[tr], y[tr]); p[te] = m.predict_proba(X[te])[:, 1]
    return p

def make_lr():
    return make_pipeline(StandardScaler(), LogisticRegression(class_weight='balanced', max_iter=2000, C=1.0))

results_cv, results_val, probs_val = {}, {}, {}
y_tr, y_va = train.label.values, val.label.values"""),
md("""## 1. Naive baseline: always "anemic"

Every photo gets probability 1. Recall is 1.0 by construction, and precision equals the anemic share. AUROC is undefined (no ranking)."""),
code("""results_cv['naive_always_anemic'] = M.binary_metrics(y_tr, np.ones(len(y_tr)))
results_val['naive_always_anemic'] = M.binary_metrics(y_va, np.ones(len(y_va)))
probs_val['naive_always_anemic'] = np.ones(len(y_va))
M.metrics_table(results_val).round(3)"""),
md("""## 2. Logistic regression on mean eyelid colour

Features: mean R, G, B over conjunctiva pixels only (computed in notebook 01, background excluded). Standardised, then logistic regression with balanced class weights. Threshold 0.5."""),
code("""rgb = ['mean_r', 'mean_g', 'mean_b']
X_tr, X_va = train[rgb].values, val[rgb].values
p_oof = oof_probs(X_tr, y_tr, make_lr)
results_cv['logreg_mean_rgb'] = M.binary_metrics(y_tr, p_oof)
lr_rgb = make_lr().fit(X_tr, y_tr)
probs_val['logreg_mean_rgb'] = lr_rgb.predict_proba(X_va)[:, 1]
results_val['logreg_mean_rgb'] = M.binary_metrics(y_va, probs_val['logreg_mean_rgb'])
coef = pd.Series(lr_rgb[-1].coef_[0], index=rgb).round(3)
print('coefficients (standardised features):', coef.to_dict())
M.metrics_table({'cv': results_cv['logreg_mean_rgb'], 'val': results_val['logreg_mean_rgb']}).round(3)"""),
md("""### 2b. Exploratory: colour ratios instead of raw colour

Finding G8 showed that lighting and camera change overall brightness a lot. Ratios such as R/(R+G+B) are less affected by brightness. This variant is **exploratory**: it tells us whether lighting is hiding the colour signal, but it is not one of the baselines in the project guide."""),
code("""def ratio_feats(df):
    s = df[rgb].sum(1)
    return np.c_[df.mean_r / s, df.mean_g / s, df.mean_r / df.mean_g.clip(lower=1)]
Xr_tr, Xr_va = ratio_feats(train), ratio_feats(val)
results_cv['logreg_colour_ratios'] = M.binary_metrics(y_tr, oof_probs(Xr_tr, y_tr, make_lr))
lr_ratio = make_lr().fit(Xr_tr, y_tr)
probs_val['logreg_colour_ratios'] = lr_ratio.predict_proba(Xr_va)[:, 1]
results_val['logreg_colour_ratios'] = M.binary_metrics(y_va, probs_val['logreg_colour_ratios'])
M.metrics_table({'cv': results_cv['logreg_colour_ratios'], 'val': results_val['logreg_colour_ratios']}).round(3)"""),
md("""## 3. First CNN: MobileNetV2 as a fixed feature extractor

Each photo is prepared with `preprocess.prepare_conjunctiva` (crop, turn horizontal, black background, 128 × 384) and passed through MobileNetV2 pretrained on ImageNet, **without any training of the network**. The 1,280 pooled features feed a logistic regression (standardised, balanced weights, stronger regularisation C = 0.1 because there are many features and few photos).

This is the quickest way to see whether CNN features carry more than average colour. Fine-tuning comes in notebook 03."""),
code("""def load_prepared(df):
    return np.stack([preprocess.prepare_conjunctiva(data.load_rgba(paths.GHANA_RAW / f)) for f in df.file])
img_tr, img_va = load_prepared(train), load_prepared(val)
net = models.build_model('mobilenet_v2').eval()
def embeddings(imgs, bs=32):
    out = []
    for i in range(0, len(imgs), bs):
        x = torch.from_numpy(np.stack([preprocess.to_tensor_array(im) for im in imgs[i:i + bs]]))
        out.append(models.embed(net, x).numpy())
    return np.concatenate(out)
E_tr, E_va = embeddings(img_tr), embeddings(img_va)
print('embeddings', E_tr.shape, E_va.shape)"""),
code("""def make_lr_emb():
    return make_pipeline(StandardScaler(), LogisticRegression(class_weight='balanced', max_iter=5000, C=0.1))
results_cv['mobilenetv2_frozen_logreg'] = M.binary_metrics(y_tr, oof_probs(E_tr, y_tr, make_lr_emb))
cnn0 = make_lr_emb().fit(E_tr, y_tr)
probs_val['mobilenetv2_frozen_logreg'] = cnn0.predict_proba(E_va)[:, 1]
results_val['mobilenetv2_frozen_logreg'] = M.binary_metrics(y_va, probs_val['mobilenetv2_frozen_logreg'])
M.metrics_table({'cv': results_cv['mobilenetv2_frozen_logreg'], 'val': results_val['mobilenetv2_frozen_logreg']}).round(3)"""),
md("""## 4. Comparison

Tables at threshold 0.5. 95% bootstrap confidence intervals are shown for the validation set: with 79 photos (48 anemic), one more or one fewer anemic child caught moves recall by about 2 points, so small differences are not meaningful."""),
code("""print('5-fold cross-validation on train (out-of-fold, n=356)')
cv_tab = M.metrics_table(results_cv).round(3); cv_tab"""),
code("""print('validation set (n=79)')
val_tab = M.metrics_table(results_val).round(3)
for name in results_val:
    if name == 'naive_always_anemic':
        continue
    for met in ('recall', 'f1', 'auroc'):
        lo, hi = M.bootstrap_ci(y_va, probs_val[name], 0.5, met)
        val_tab.loc[name, f'{met}_95ci'] = f'{lo:.2f}-{hi:.2f}'
val_tab"""),
md("""### Threshold for recall ≥ 0.80

The project target is anemic recall ≥ 0.80. At threshold 0.5 the models do not reach it. Below, each model's threshold is chosen on its **cross-validation** (out-of-fold) probabilities to give recall ≥ 0.80, then applied unchanged to the validation set. This shows what the target costs in false alarms (lower specificity)."""),
code("""oof = {'logreg_mean_rgb': oof_probs(X_tr, y_tr, make_lr),
       'logreg_colour_ratios': oof_probs(Xr_tr, y_tr, make_lr),
       'mobilenetv2_frozen_logreg': oof_probs(E_tr, y_tr, make_lr_emb)}
res_t = {}
for name, p in oof.items():
    t = M.threshold_for_recall(y_tr, p, 0.80)
    res_t[name] = M.binary_metrics(y_va, probs_val[name], t)
res_t['naive_always_anemic'] = results_val['naive_always_anemic']
thr_tab = M.metrics_table(res_t).round(3); thr_tab"""),
code("""fig, ax = plt.subplots(1, 2, figsize=(11, 4.2))
for name in ['logreg_mean_rgb', 'logreg_colour_ratios', 'mobilenetv2_frozen_logreg']:
    fpr, tpr, _ = roc_curve(y_va, probs_val[name])
    ax[0].plot(fpr, tpr, label=f"{name} (AUROC {results_val[name]['auroc']:.2f})")
ax[0].plot([0, 1], [0, 1], 'k--', lw=0.8, label='chance / naive')
ax[0].axhline(0.8, color='grey', lw=0.6, ls=':'); ax[0].set_xlabel('1 - specificity (false alarm rate)'); ax[0].set_ylabel('recall (anemic caught)')
ax[0].set_title('ROC, validation set'); ax[0].legend(fontsize=7)
names = list(results_val)
x = np.arange(len(names)); w = 0.25
for k, met in enumerate(['recall', 'f1', 'specificity']):
    ax[1].bar(x + (k - 1) * w, [results_val[n][met] for n in names], w, label=met)
ax[1].set_xticks(x, [n.replace('_', '\\n') for n in names], fontsize=6); ax[1].set_ylim(0, 1.05); ax[1].legend(fontsize=7)
ax[1].set_title('validation set, threshold 0.5')
plt.tight_layout(); plt.savefig(paths.FIGURES / '02_baselines_val.png', dpi=120); plt.close()

fig, axs = plt.subplots(1, len(names), figsize=(3.1 * len(names), 2.8))
for a, n in zip(axs, names):
    r = results_val[n]; cm = np.array([[r['tn'], r['fp']], [r['fn'], r['tp']]])
    a.imshow(cm, cmap='Blues')
    for (i, j), v in np.ndenumerate(cm):
        a.text(j, i, v, ha='center', va='center', fontsize=11)
    a.set_xticks([0, 1], ['pred not', 'pred anemic'], fontsize=7); a.set_yticks([0, 1], ['true not', 'true anemic'], fontsize=7)
    a.set_title(n, fontsize=7)
plt.tight_layout(); plt.savefig(paths.FIGURES / '02_confusion_val.png', dpi=120); plt.close()
print('figures saved')"""),
code("""out = dict(cv_train=cv_tab.to_dict('index'), val_t05=M.metrics_table(results_val).to_dict('index'),
           val_ci=val_tab.filter(like='_95ci').to_dict('index'), val_recall80_threshold=thr_tab.to_dict('index'))
(paths.REPORTS / '02_baseline_metrics.json').write_text(json.dumps(out, indent=2, default=float))
print('saved reports/02_baseline_metrics.json')"""),
]
nb = nbf.v4.new_notebook(cells=cells, metadata={"kernelspec": {"name": "python3", "display_name": "Python 3"}})
nbf.write(nb, Path(__file__).with_name("02_baselines.ipynb"))
print("written")
