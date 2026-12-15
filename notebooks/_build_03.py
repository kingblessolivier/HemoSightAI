"""Builds notebooks/03_model_selection_and_training.ipynb."""
import nbformat as nbf
from pathlib import Path

md, code = nbf.v4.new_markdown_cell, nbf.v4.new_code_cell
cells = [
md("""# 03 · Choosing the algorithm and training the main model

**Part A, choice.** MobileNetV2 vs EfficientNet-B0, both pretrained on ImageNet and fine-tuned with the **same recipe**, compared with the same 5-fold grouped cross-validation on the training set as the baselines (notebook 02). The winner is the backbone with the higher out-of-fold AUROC. If the difference is within noise, the smaller and faster model wins (the app runs on CPU).

**Part B, final model.** Train the chosen backbone on the full training set. Keep the epoch with the best validation AUROC, then set the decision threshold on the validation set so that anemic recall ≥ 0.80. Save the weights and a model card.

The test set is still not used (decision D13).

**Training recipe** (`src/hemosight/train.py`, decision D15):
- Input: `prepare_conjunctiva`, 128 × 384, ImageNet normalisation.
- Fine-tune the last 4 feature blocks plus a new head (Dropout 0.3 + Linear → 1 logit); earlier blocks frozen.
- AdamW, learning rate 1e-3 for the head and 2e-4 for the backbone, one-cycle schedule, weight decay 1e-4, batch 32, 20 epochs.
- Loss: binary cross-entropy with `pos_weight` = non-anemic / anemic, to balance the classes.
- Augmentation: horizontal and vertical flips, rotation ±10°, shift ±5%, scale 0.9–1.1, brightness ±10%. **No hue or saturation changes**, which would erase the small colour difference we are trying to detect.
- Prediction averages the 4 flips (test-time augmentation)."""),
code("""import sys, json, time
from pathlib import Path
ROOT = Path.cwd().parent if Path.cwd().name == 'notebooks' else Path.cwd()
sys.path.insert(0, str(ROOT / 'src'))
import numpy as np, pandas as pd, torch, matplotlib
matplotlib.use('Agg')
import matplotlib.pyplot as plt
from dataclasses import asdict
from sklearn.model_selection import StratifiedGroupKFold
from hemosight import data, paths, preprocess, metrics as M, train as TR

SEED = 42
torch.set_num_threads(max(1, torch.get_num_threads()))
photos = pd.read_csv(paths.DATA_PROCESSED / 'ghana_photos.csv')
train = photos[photos.split == 'train'].reset_index(drop=True)
val = photos[photos.split == 'val'].reset_index(drop=True)
prep = lambda df: np.stack([preprocess.prepare_conjunctiva(data.load_rgba(paths.GHANA_RAW / f)) for f in df.file])
img_tr, img_va = prep(train), prep(val)
y_tr, y_va = train.label.values, val.label.values
folds = list(StratifiedGroupKFold(n_splits=5, shuffle=True, random_state=SEED).split(train, y_tr, groups=train.group_id))
print('train', img_tr.shape, 'val', img_va.shape, '| torch threads', torch.get_num_threads())"""),
md("## Part A · 5-fold cross-validation for each backbone"),
code("""cv_runs = {}
for bb in ['mobilenet_v2', 'efficientnet_b0']:
    t0 = time.time(); oof = np.zeros(len(y_tr)); fold_auc, hist = [], []
    for k, (a, b) in enumerate(folds):
        cfg = TR.TrainConfig(backbone=bb, seed=SEED + k)
        model, h = TR.fit(cfg, img_tr[a], y_tr[a], img_tr[b], y_tr[b], select_best=False, verbose=False)
        oof[b] = TR.predict_proba(model, img_tr[b], tta=True)
        fold_auc.append(M.binary_metrics(y_tr[b], oof[b])['auroc'])
        hist.append(pd.DataFrame(h).assign(fold=k + 1))
        print(f'{bb} fold {k + 1}: AUROC {fold_auc[-1]:.3f}')
    cv_runs[bb] = dict(oof=oof, fold_auc=fold_auc, history=pd.concat(hist), minutes=(time.time() - t0) / 60)
    print(f'{bb}: mean fold AUROC {np.mean(fold_auc):.3f} ± {np.std(fold_auc):.3f}, {cv_runs[bb]["minutes"]:.1f} min')"""),
code("""base = json.loads((paths.REPORTS / '02_baseline_metrics.json').read_text())['cv_train']
rows = {}
for name in ['naive_always_anemic', 'logreg_mean_rgb', 'mobilenetv2_frozen_logreg']:
    rows[name + ' (nb02)'] = base[name]
for bb, r in cv_runs.items():
    rows[bb + ' fine-tuned'] = M.binary_metrics(y_tr, r['oof'])
cv_tab = M.metrics_table(rows).astype(float).round(3)
for bb, r in cv_runs.items():
    cv_tab.loc[bb + ' fine-tuned', 'fold_auroc_sd'] = round(float(np.std(r['fold_auc'])), 3)
    lo, hi = M.bootstrap_ci(y_tr, r['oof'], 0.5, 'auroc'); cv_tab.loc[bb + ' fine-tuned', 'auroc_95ci'] = f'{lo:.2f}-{hi:.2f}'
cv_tab"""),
code("""# Same out-of-fold probabilities, threshold set for recall >= 0.80 (on the OOF probabilities themselves; descriptive only)
thr_rows = {}
for bb, r in cv_runs.items():
    t = M.threshold_for_recall(y_tr, r['oof'], 0.80); thr_rows[bb] = M.binary_metrics(y_tr, r['oof'], t)
M.metrics_table(thr_rows).astype(float).round(3)"""),
code("""fig, ax = plt.subplots(1, 2, figsize=(11, 3.8))
for bb, r in cv_runs.items():
    h = r['history'].dropna(subset=['val_auroc'])
    g = h.groupby('epoch')
    ax[0].plot(g.train_loss.mean(), label=bb); ax[1].plot(g.val_auroc.mean(), label=bb)
ax[0].set_title('training loss (mean of 5 folds)'); ax[1].set_title('held-out fold AUROC per epoch (mean of 5 folds)')
ax[1].axhline(base['logreg_mean_rgb']['auroc'], color='grey', ls=':', label='colour baseline')
for a in ax: a.set_xlabel('epoch'); a.legend(fontsize=8)
plt.tight_layout(); plt.savefig(paths.FIGURES / '03_cv_learning_curves.png', dpi=120); plt.close()
pd.DataFrame({bb: r['oof'] for bb, r in cv_runs.items()}).assign(label=y_tr, file=train.file).to_csv(paths.REPORTS / '03_cv_oof_probs.csv', index=False)
print('saved')"""),
md("""### Decision rule

Pick the backbone with the higher out-of-fold AUROC. If the gap is smaller than the fold-to-fold standard deviation, treat them as tied and pick **MobileNetV2** (2.2 M parameters vs 4.0 M, about 40% faster to train on CPU)."""),
code("""auc = {bb: M.binary_metrics(y_tr, r['oof'])['auroc'] for bb, r in cv_runs.items()}
sd = max(float(np.std(r['fold_auc'])) for r in cv_runs.values())
gap = auc['efficientnet_b0'] - auc['mobilenet_v2']
CHOSEN = 'efficientnet_b0' if gap > sd else 'mobilenet_v2'
print(f'OOF AUROC: {auc}; gap (EffNet - MobileNet) = {gap:.3f}; fold sd = {sd:.3f} -> chosen: {CHOSEN}')"""),
md("""## Part B · Final model

Train the chosen backbone on all 356 training photos. The epoch with the best **validation** AUROC is kept. Then the threshold is set on validation for anemic recall ≥ 0.80."""),
code("""cfg = TR.TrainConfig(backbone=CHOSEN, seed=SEED)
final, hist = TR.fit(cfg, img_tr, y_tr, img_va, y_va, select_best=True, verbose=True)
sel = hist[-1]; print('selected:', sel)
p_va = TR.predict_proba(final, img_va, tta=True)
THRESHOLD = M.threshold_for_recall(y_va, p_va, 0.80)
res = {'final @0.5': M.binary_metrics(y_va, p_va, 0.5), f'final @{THRESHOLD:.3f} (recall>=0.80)': M.binary_metrics(y_va, p_va, THRESHOLD)}
val_base = json.loads((paths.REPORTS / '02_baseline_metrics.json').read_text())
res['naive (nb02)'] = val_base['val_t05']['naive_always_anemic']
res['logreg_mean_rgb @recall80 thr (nb02)'] = val_base['val_recall80_threshold']['logreg_mean_rgb']
res['mobilenetv2_frozen @recall80 thr (nb02)'] = val_base['val_recall80_threshold']['mobilenetv2_frozen_logreg']
val_tab = M.metrics_table(res).astype(float).round(3)
for met in ('recall', 'f1', 'auroc'):
    lo, hi = M.bootstrap_ci(y_va, p_va, THRESHOLD, met); val_tab.loc[f'final @{THRESHOLD:.3f} (recall>=0.80)', f'{met}_95ci'] = f'{lo:.2f}-{hi:.2f}'
val_tab"""),
code("""h = pd.DataFrame(hist[:-1])
fig, ax = plt.subplots(figsize=(6, 3.5))
ax.plot(h.epoch, h.val_auroc, label='val AUROC'); ax.plot(h.epoch, h.val_f1, label='val F1 @0.5'); ax.plot(h.epoch, h.train_loss, label='train loss')
ax.axvline(sel['selected_epoch'], color='k', ls=':', lw=0.8, label='kept epoch'); ax.legend(fontsize=8); ax.set_xlabel('epoch')
plt.tight_layout(); plt.savefig(paths.FIGURES / '03_final_training.png', dpi=120); plt.close()

weights = paths.MODELS / f'hemosight_{CHOSEN}.pt'
torch.save(final.state_dict(), weights)
card = dict(model=f'hemosight_{CHOSEN}', backbone=CHOSEN, weights_file=weights.name, created='2026-12-15',
            input=dict(height=preprocess.INPUT_SIZE[0], width=preprocess.INPUT_SIZE[1], preprocessing='hemosight.preprocess.prepare_conjunctiva + ImageNet normalisation', tta='mean of 4 flips'),
            threshold=THRESHOLD, threshold_rule='highest threshold with anemic recall >= 0.80 on the validation set',
            train_config={k: v for k, v in asdict(cfg).items() if k != 'log'}, selected_epoch=sel['selected_epoch'],
            training_data='Ghana conjunctiva nt7r8hv2pz, 356 unique photos (train split), children under 5',
            validation=val_tab.loc[f'final @{THRESHOLD:.3f} (recall>=0.80)'].to_dict(),
            cv_oof_auroc=auc, limitations=['Trained on children from Ghana only; not validated on Rwandan children.',
                                           'Input must be a cut-out of the palpebral conjunctiva (see decision D5).',
                                           'Screening aid only: a blood test is needed to confirm anemia.'])
(paths.MODELS / 'model_card.json').write_text(json.dumps(card, indent=2, default=float))
(paths.REPORTS / '03_model_metrics.json').write_text(json.dumps(dict(cv=cv_tab.to_dict('index'), val=val_tab.to_dict('index'), chosen=CHOSEN,
    threshold=THRESHOLD, selected_epoch=sel['selected_epoch'], cv_minutes={k: v['minutes'] for k, v in cv_runs.items()}), indent=2, default=float))
print('saved', weights.name, 'threshold', round(THRESHOLD, 4))"""),
]
nb = nbf.v4.new_notebook(cells=cells, metadata={"kernelspec": {"name": "python3", "display_name": "Python 3"}})
nbf.write(nb, Path(__file__).with_name("03_model_selection_and_training.ipynb"))
print("written")
