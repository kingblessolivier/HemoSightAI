"""Builds notebooks/01_data_cleaning_and_split.ipynb from the cells below.

Kept as a script so the notebook's code can be reviewed in plain text and rebuilt.
Run:  .venv/Scripts/python notebooks/_build_01.py
Then: .venv/Scripts/jupyter nbconvert --to notebook --execute --inplace notebooks/01_data_cleaning_and_split.ipynb
"""
import nbformat as nbf
from pathlib import Path

md, code = nbf.v4.new_markdown_cell, nbf.v4.new_code_cell
cells = [
md("""# 01 · Data cleaning and train/validation/test split

**Goal.** Turn the raw downloads into clean, de-duplicated tables and a fixed split that every later notebook uses.

**Inputs** (never modified): `data/raw/ghana_conjunctiva_nt7r8hv2pz/`, `data/raw/eyes_defy_anemia/dataset_anemia/`, `data/raw/roboflow_anemia_v1/`.

**Outputs** (in `data/processed/`):
- `ghana_files.csv`: one row per file in the Ghana release, with hashes and mean colour.
- `ghana_photos.csv`: one row per unique photo, with its duplicate group and its split.
- `eyes_defy.csv`: one row per Eyes-defy-anemia patient, with Hb, sex, age and labels.

Findings and changes are written up in `docs/01_data_quality_log.md`. Decisions are in `docs/decisions_log.md`.

Rerunning this notebook from the top gives the same outputs (fixed random seed)."""),
code("""import sys, json
from pathlib import Path
ROOT = Path.cwd().parent if Path.cwd().name == 'notebooks' else Path.cwd()
sys.path.insert(0, str(ROOT / 'src'))

import numpy as np, pandas as pd, matplotlib
matplotlib.use('Agg')
import matplotlib.pyplot as plt
from PIL import Image
from sklearn.model_selection import train_test_split

from hemosight import data, paths
SEED = 42
pd.set_option('display.width', 160)
print('project root:', paths.ROOT)"""),
md("## 1. Raw inventory"),
code("""def count(p, pattern):
    return len(list(Path(p).rglob(pattern)))
inv = pd.DataFrame([
    dict(dataset='Ghana conjunctiva (nt7r8hv2pz)', png=count(paths.GHANA_RAW, '*.png'), jpg=count(paths.GHANA_RAW, '*.jpg'), xlsx=count(paths.GHANA_RAW, '*.xlsx')),
    dict(dataset='Eyes-defy-anemia', png=count(paths.EYES_DEFY_RAW, '*.png'), jpg=count(paths.EYES_DEFY_RAW, '*.jpg'), xlsx=count(paths.EYES_DEFY_RAW, '*.xlsx')),
    dict(dataset='Roboflow anemia v1 (excluded, D3)', png=count(paths.ROBOFLOW_RAW, '*.png'), jpg=count(paths.ROBOFLOW_RAW, '*.jpg'), xlsx=0),
])
inv"""),
md("""## 2. Ghana release: index every file

For each of the 4,262 files: open it (checks it is readable), record size, how many pixels are conjunctiva (not transparent), the mean R/G/B of those pixels, the file's MD5, and an **orientation-invariant hash** (`photo_key`) that is the same for a photo and all its 90° rotations and flips. This takes about 1–2 minutes."""),
code("""files = data.index_ghana(paths.GHANA_RAW)
files.to_csv(paths.DATA_PROCESSED / 'ghana_files.csv', index=False)
print(len(files), 'files indexed, all readable')
files.groupby(['subset', 'label']).size().rename('files')"""),
md("""## 3. Exact duplicates

- **Byte-identical files** share a `file_md5`.
- **Rotation/flip copies** share a `photo_key`. These are augmentations the dataset authors added (each photo appears up to 12 times).
- A `photo_key` that spans **several base IDs** (e.g. `Anemic-015` and `Anemic-001FV`) is the same photo saved under two names. It must be counted once.
- A `photo_key` with **two labels** would be a contradiction."""),
code("""print('byte-identical groups with >1 file:', (files.groupby('file_md5').size() > 1).sum())
g = files.groupby('photo_key')
photo = g.agg(
    file=('file', lambda s: sorted(s, key=lambda x: (len(x), x))[0]),
    base_ids=('base_id', lambda s: ';'.join(sorted(set(s)))),
    n_base_ids=('base_id', 'nunique'),
    subset=('subset', lambda s: ';'.join(sorted(set(s)))),
    labels=('label', 'nunique'),
    label=('label', 'first'),
    n_copies=('file', 'size'),
    conj_pixels=('conj_pixels', 'first'),
    mean_r=('mean_r', 'first'), mean_g=('mean_g', 'first'), mean_b=('mean_b', 'first'),
).reset_index()
print('unique photos:', len(photo))
print('photos whose copies carry two different labels:', (photo['labels'] > 1).sum())
print('photos saved under more than one ID:', (photo['n_base_ids'] > 1).sum())
print('copies per photo:', photo['n_copies'].value_counts().sort_index().to_dict())
photo['label'].map({1: 'anemic', 0: 'not anemic'}).value_counts()"""),
code("""# Examples of one photo saved under several IDs
photo.loc[photo['n_base_ids'] > 1, ['file', 'base_ids', 'n_copies', 'label']].head(10)"""),
md("""## 4. Near-duplicates

Exact hashing misses copies that were re-saved, re-scaled or slightly re-cropped.

*First attempt (rejected):* a 64-bit perceptual hash (dHash). Every cut-out is a similar crescent on an empty background, so 22,896 pairs of **different** photos came within distance 6 and the grouping merged almost the whole dataset into 2 groups.

*Method used:* each photo is cropped to the conjunctiva, turned so its long side is horizontal, and shrunk to a 64 × 16 colour thumbnail. Two photos are compared by the mean absolute pixel difference (0–255 scale), taking the best of 4 flips. A visual check of the closest pairs (figure `01_near_duplicate_pairs.png`) showed that pairs up to about 5.5 are the same photo re-saved or re-cropped, while pairs above about 6 are different photos.

**Rule:** difference ≤ 6.0 means *possibly the same photo*. Such photos are **not deleted**; they are put in one *group*, and a group always goes to a single split, so no photo can leak from training into testing."""),
code("""imgs = {k: data.load_rgba(paths.GHANA_RAW / f) for k, f in zip(photo['photo_key'], photo['file'])}
keys = list(photo['photo_key'])
thumbs = np.stack([data.aligned_thumbnail(imgs[k]) for k in keys])
mad = data.pairwise_min_mad(thumbs)
NEAR_DUP = 6.0
iu = np.triu_indices(len(keys), 1)
pairs = pd.DataFrame({'a': np.array(keys)[iu[0]], 'b': np.array(keys)[iu[1]], 'dist': mad[iu].round(2)})
pairs = pairs[pairs.dist <= 10].sort_values('dist').reset_index(drop=True)
print('nearest-neighbour difference per photo, percentiles 1/5/10/25/50:', np.percentile(mad.min(1), [1, 5, 10, 25, 50]).round(2))
print('pairs with difference <= 6.0 (grouped):', (pairs.dist <= NEAR_DUP).sum())
pd.cut(pairs.dist, [0, 1, 2, 3, 4, 5, 6, 8, 10]).value_counts().sort_index()"""),
code("""def show_pairs(df, n=12, fname='01_near_duplicate_pairs.png'):
    df = df.head(n)
    lab = dict(zip(photo.photo_key, photo.label)); fn = dict(zip(photo.photo_key, photo.file))
    fig, ax = plt.subplots(len(df), 2, figsize=(5, 1.6 * len(df)))
    for r, (_, p) in enumerate(df.iterrows()):
        for c, k in enumerate((p.a, p.b)):
            ax[r, c].imshow(imgs[k]); ax[r, c].axis('off')
            ax[r, c].set_title(f"{fn[k][:22]} y={lab[k]} d={p.dist}", fontsize=6)
    plt.tight_layout(); plt.savefig(paths.FIGURES / fname, dpi=110); plt.close()
    return paths.FIGURES / fname
# closest pairs, and the pairs just under / just over the cut-off, for the visual check
show_pairs(pd.concat([pairs.head(8), pairs[(pairs.dist > 4) & (pairs.dist <= 8)].head(12)]), n=20)"""),
md("""### Same photo, two labels

Near-duplicate pairs whose two photos carry **different labels** are shown in `01_mixed_label_pairs.png`. After looking at each pair:
- `Anemic-203.png` and `Non-Anemic-203.png` are the **same photo** filed once as anemic and once as not anemic. The true label is unknown, so **both are excluded**.
- The other mixed pairs (`Anemic-159`/`Non-Anemic-095`, `Anemic-159`/`Non-Anemic-097`, `Anemic-203`/`Non-Anemic-122`, `Anemic-Conj-N-0042`/`Non-anemic-Con-011`, `Anemic-Conj-N-0042`/`Non-Anemic-123`, `Non-Anemic-103`/`Anemic-142`) are **different photos** with similar colour and shape. They keep their labels. Because they fall under the 6.0 cut-off they are still grouped, which only means they share a split."""),
code("""lab = dict(zip(photo.photo_key, photo.label)); fn = dict(zip(photo.photo_key, photo.file))
mixed = pairs[(pairs.dist <= NEAR_DUP) & (pairs.a.map(lab) != pairs.b.map(lab))]
print(mixed.assign(a=mixed.a.map(fn), b=mixed.b.map(fn)).to_string(index=False))
show_pairs(mixed, n=len(mixed), fname='01_mixed_label_pairs.png')
EXCLUDE = {'Anemic-203.png': 'same photo as Non-Anemic-203.png with the opposite label',
           'Non-Anemic-203.png': 'same photo as Anemic-203.png with the opposite label'}
photo['excluded'] = photo['file'].map(EXCLUDE).fillna('')
print('excluded photos:', (photo.excluded != '').sum())"""),
code("""# Union-find: photos linked by a near-duplicate pair (difference <= 6.0) share one group_id
parent = {k: k for k in keys}
def find(x):
    while parent[x] != x:
        parent[x] = parent[parent[x]]; x = parent[x]
    return x
for _, p in pairs[pairs.dist <= NEAR_DUP].iterrows():
    parent[find(p.a)] = find(p.b)
photo['group_root'] = photo['photo_key'].map(find)
photo['group_id'] = photo['group_root'].rank(method='dense').astype(int)
grp = photo.groupby('group_id').agg(size=('photo_key', 'size'), labels=('label', 'nunique'))
print('groups:', len(grp), '| groups with >1 photo:', (grp['size'] > 1).sum(), '| groups mixing labels:', (grp['labels'] > 1).sum())"""),
md("""## 5. Image size and colour checks

- Very small cut-outs carry little colour information. We flag photos with fewer than 2,000 conjunctiva pixels.
- The `-Con` / `-Conj` sub-collections looked different (one sample was brown). We compare mean colour by sub-collection and label."""),
code("""photo['small'] = photo['conj_pixels'] < 2000
print('photos with < 2,000 conjunctiva pixels:', photo['small'].sum())
print(photo['conj_pixels'].describe().round(0).to_dict())
photo['subset_main'] = photo['subset'].str.split(';').str[0]
photo.groupby(['subset_main', 'label'])[['mean_r', 'mean_g', 'mean_b']].agg(['mean', 'count']).round(1)"""),
code("""fig, axes = plt.subplots(1, 3, figsize=(13, 3.5), sharey=True)
for ax, ch in zip(axes, ['mean_r', 'mean_g', 'mean_b']):
    order = sorted(photo['subset_main'].unique())
    ax.boxplot([photo.loc[(photo.subset_main == s), ch] for s in order], tick_labels=[s.replace('-', '-\\n') for s in order])
    ax.set_title(ch.replace('mean_', 'mean ').upper()); ax.tick_params(labelsize=7)
plt.tight_layout(); plt.savefig(paths.FIGURES / '01_colour_by_subset.png', dpi=110); plt.close()

# Visual sample: 6 photos per sub-collection
subs = sorted(photo['subset_main'].unique())
fig, ax = plt.subplots(len(subs), 6, figsize=(10, 1.5 * len(subs)))
rng = np.random.default_rng(SEED)
for r, s in enumerate(subs):
    ks = photo.loc[photo.subset_main == s, 'photo_key'].values
    for c, k in enumerate(rng.choice(ks, size=min(6, len(ks)), replace=False)):
        im = imgs[k].copy(); im[im[..., 3] == 0] = [235, 235, 235, 255]
        ax[r, c].imshow(im); ax[r, c].axis('off')
    ax[r, 0].set_title(s, fontsize=8, loc='left')
plt.tight_layout(); plt.savefig(paths.FIGURES / '01_samples_by_subset.png', dpi=110); plt.close()
print('saved figures')"""),
md("""## 6. Eyes-defy-anemia

One row per patient. Hb values written with a decimal comma (`15,1`) are parsed; `_` means missing. Labels:
- `anemic_who_adult`: WHO adult cut-offs (women < 12, men < 13 g/dL). This is the clinically correct label for these adult patients and is used to evaluate.
- `anemic_hb_lt11`: Hb < 11 g/dL, the child cut-off our model is trained on. Reported for comparison only."""),
code("""eyes = data.index_eyes_defy(paths.EYES_DEFY_RAW)
eyes['usable'] = eyes['hb'].notna() & eyes['palpebral_mask'].notna()
eyes.to_csv(paths.DATA_PROCESSED / 'eyes_defy.csv', index=False)
print('patients:', len(eyes), '| missing Hb:', eyes.hb.isna().sum(), '| missing palpebral mask:', eyes.palpebral_mask.isna().sum(), '| usable:', eyes.usable.sum())
print(eyes.loc[~eyes.usable, ['patient_id', 'hb', 'palpebral_mask', 'note']])
eyes[eyes.usable].groupby('country').agg(n=('hb', 'size'), hb_min=('hb', 'min'), hb_max=('hb', 'max'), age_min=('age', 'min'), age_max=('age', 'max'),
    female=('sex', lambda s: (s == 'F').sum()), anemic_who=('anemic_who_adult', 'sum'), anemic_lt11=('anemic_hb_lt11', 'sum'))"""),
md("""## 7. Split the Ghana photos: 70 / 15 / 15

- Unit of splitting: the **group** (a unique photo plus any near-duplicates), so no photo or copy appears in two sets.
- Stratified by label, so each set keeps the same anemic share.
- Fixed seed 42. The test set is not looked at again until the final evaluation (notebook 03).
- Rotation/flip copies are not used: we keep one file per photo and do our own augmentation during training."""),
code("""use = photo[photo.excluded == '']
groups = use.groupby('group_id').agg(label=('label', 'max')).reset_index()  # a mixed group is stratified as anemic
g_train, g_tmp = train_test_split(groups, test_size=0.30, stratify=groups['label'], random_state=SEED)
g_val, g_test = train_test_split(g_tmp, test_size=0.50, stratify=g_tmp['label'], random_state=SEED)
split_of = {**{g: 'train' for g in g_train.group_id}, **{g: 'val' for g in g_val.group_id}, **{g: 'test' for g in g_test.group_id}}
photo['split'] = photo['group_id'].map(split_of)
photo.loc[photo.excluded != '', 'split'] = 'excluded'
assert photo['split'].notna().all()
assert photo[photo.excluded == ''].groupby('group_id')['split'].nunique().max() == 1  # a group never spans two sets
summary = photo[photo.excluded == ''].groupby('split').agg(photos=('label', 'size'), anemic=('label', 'sum'))
summary['anemic_share'] = (summary['anemic'] / summary['photos']).round(3)
summary.loc[['train', 'val', 'test']]"""),
code("""cols = ['photo_key', 'group_id', 'split', 'file', 'label', 'base_ids', 'subset', 'n_copies', 'conj_pixels', 'small', 'mean_r', 'mean_g', 'mean_b', 'excluded']
photo[cols].sort_values(['split', 'file']).to_csv(paths.DATA_PROCESSED / 'ghana_photos.csv', index=False)
stats = dict(files=len(files), unique_photos=len(photo), groups=int(photo.group_id.nunique()),
             near_dup_pairs_le6=int((pairs.dist <= NEAR_DUP).sum()), multi_id_photos=int((photo.n_base_ids > 1).sum()),
             label_conflicts_exact=int((photo.labels > 1).sum()), excluded=int((photo.excluded != '').sum()),
             small_photos=int(photo.small.sum()),
             split=summary.loc[['train', 'val', 'test']].to_dict('index'),
             eyes_defy_usable=int(eyes.usable.sum()))
(paths.DATA_PROCESSED / 'cleaning_stats.json').write_text(json.dumps(stats, indent=2))
stats"""),
]
nb = nbf.v4.new_notebook(cells=cells, metadata={"kernelspec": {"name": "python3", "display_name": "Python 3"}})
nbf.write(nb, Path(__file__).with_name("01_data_cleaning_and_split.ipynb"))
print("written")
