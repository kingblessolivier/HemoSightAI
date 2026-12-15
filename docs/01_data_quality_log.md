# 01 · Data quality log

**Stage:** Prepare the data (Class 2 deliverable).
**Notebook:** [notebooks/01_data_cleaning_and_split.ipynb](../notebooks/01_data_cleaning_and_split.ipynb) (built from `notebooks/_build_01.py`)
**Code:** [src/hemosight/data.py](../src/hemosight/data.py)
**Outputs:** `data/processed/ghana_files.csv`, `ghana_photos.csv`, `eyes_defy.csv`, `cleaning_stats.json`, figures in `reports/figures/01_*.png`
**Date:** 2026-12-15

This log records, for each dataset, **what we checked, what we found, and what we changed**. Raw files in `data/raw/` were never edited; every change below is applied in code, so rerunning the notebook reproduces it.

## Datasets used

| Dataset | Role | Patients | Labels available |
| --- | --- | --- | --- |
| Ghana conjunctiva, Mendeley `nt7r8hv2pz` v1 | Training, validation and test | Children under 5, 10 hospitals in Ghana | Anemic / not anemic (from file name). No Hb, age or sex. |
| Eyes-defy-anemia (Italy and India) | External test, Hb regression, checks by age and sex | Adults 19 to 88 | Lab Hb, sex, age |
| Roboflow "anemia detection v1" | **Not used** (decision D3) | Italy and India | Anemic / normal only |

Why not CP-AnemiC: it was removed from Mendeley at the authors' request (decision D1).

---

## A. Ghana conjunctiva dataset

### What we checked
1. Every file opens as an image.
2. File types, image sizes and colour mode.
3. Byte-identical files.
4. Rotated or flipped copies of the same photo.
5. The same photo saved under two different IDs.
6. Near-duplicates: the same photo re-saved or re-cropped.
7. The same photo carrying two different labels.
8. Very small cut-outs with little colour information.
9. Colour differences between sub-collections and between classes.

### What we found

| # | Finding | Numbers |
| --- | --- | --- |
| G1 | All 4,262 files open. All are RGBA PNG. The conjunctiva is already cut out and the background is transparent (about 74% of each image on average). | 4,262 readable, 0 broken |
| G2 | Most files are copies that the dataset authors made by rotating and flipping each photo (their "augmentation" from 710 to 4,260). Only **514 unique photos** remain: 291 anemic, 223 not anemic. | Copies per photo: mostly 6 or 12, one photo 36 times |
| G3 | 9 photos are saved under more than one ID, e.g. `Anemic-015` = `Anemic-001FV` = `Anemic-001RA`, `Anemic-040` = `Anemic-041`, `Anemic-107` = `Anemic-126`. | 9 photos |
| G4 | A perceptual hash (dHash) cannot find near-duplicates here. Every cut-out is a similar crescent on an empty background, so 22,896 pairs of **different** photos looked "near-identical". | Method rejected |
| G5 | A colour-thumbnail comparison (see the method below) finds **48 near-duplicate pairs** (difference ≤ 6.0 on a 0–255 scale). Examples: `Anemic-001` vs `Anemic-015` (0.57), `Anemic-016` vs `Anemic-017` (3.5), `Anemic-141` vs `Anemic-142` (4.4). | 48 pairs → 472 groups |
| G6 | `Anemic-203.png` and `Non-Anemic-203.png` are **the same photo with opposite labels**. | 1 pair |
| G7 | 38 photos have fewer than 2,000 conjunctiva pixels (the smallest has 742). They are kept, but flagged in the `small` column. | 38 photos |
| G8 | **Colour varies hugely within each class**: pale pink, orange, purple and dark brown cut-outs appear in both classes. This comes from different cameras, lighting and white balance. There is no white reference in the image, so it cannot be calibrated. | See `01_samples_by_subset.png` |
| G9 | The difference in mean colour between classes is small compared to that spread. Median mean red is 199 (not anemic) vs 188 (anemic); green and blue overlap almost completely. Dark images are about as common in both classes (24% vs 20%), so darkness alone is not a shortcut the model can learn. | See `01_colour_by_subset.png` |
| G10 | The sub-collections (`Anemic`, `Anemic-Conj`, `Anemic-Conj-N`, `Non-Anemic`, `Non-anemic-Con`) have similar colour ranges. The brown sample seen earlier in `Non-anemic-Con` is one of the dark images described in G8, not a separate problem. | — |
| G11 | The release has no Hb values, ages or sexes, only the class in the file name. | — |

**Near-duplicate method (G5).** Each photo is cropped to the conjunctiva, turned so its long side is horizontal, and shrunk to a 64 × 16 colour thumbnail with a black background. Two photos are compared by the mean absolute pixel difference, taking the smallest over 4 flips. We looked at the closest pairs (`01_near_duplicate_pairs.png`): pairs up to about 5.5 were the same photo, and pairs above 6 were different photos. The cut-off is 6.0. It is deliberately generous: a wrongly grouped pair costs nothing except that both photos go to the same split.

### What we changed

| Change | Reason | Effect |
| --- | --- | --- |
| Keep **one file per unique photo** (the shortest file name) and ignore the authors' rotated and flipped copies. | The copies would otherwise appear in both training and test, making results look much better than they are. We apply our own augmentation during training. | 4,262 files → 514 photos |
| Group near-duplicates (difference ≤ 6.0) and keep each group inside one split. | Prevents the same photo leaking between train, validation and test. | 514 photos → 472 groups |
| Exclude `Anemic-203.png` and `Non-Anemic-203.png`. | Same photo, opposite labels; the true label is unknown. | 512 photos used |
| Split groups 70/15/15, stratified by label, seed 42. A group with mixed labels counts as anemic for the stratification. | Keeps the anemic share similar in every set and makes the split repeatable. | See the table below |

### Final split

| Set | Photos | Anemic | Anemic share |
| --- | --- | --- | --- |
| Train | 356 | 197 | 55.3% |
| Validation | 79 | 48 | 60.8% |
| Test | 77 | 45 | 58.4% |
| **Total** | **512** | **290** | **56.6%** |

Every group sits in a single set (the notebook asserts this). The test set will not be looked at until the final evaluation.

Note on the class balance: after removing copies, the anemic share is **57%**, not the 60% stated for CP-AnemiC. A model that always says "anemic" gets about 58% accuracy on our test set.

---

## B. Eyes-defy-anemia

### What we checked
Images open; every patient folder has a photo and a palpebral mask; Hb values parse; age and sex ranges; the two mask background styles.

### What we found

| # | Finding | Numbers |
| --- | --- | --- |
| E1 | 218 patients (India 95, Italy 123), one eye photo each (3984 × 2988 JPG, taken with a Samsung S6 plus a lens attachment with its own LED light). | 218 photos |
| E2 | 187 mask PNGs contain a colour-profile block (`iCCP`) with a broken checksum. Pillow refuses to open them; OpenCV opens them. The image data itself is intact. | 187 files |
| E3 | Masks come in two styles: transparent background (most), and opaque white background (30 Italy palpebral masks). | 30 files |
| E4 | 15 Italy Hb values are written with a decimal comma (`15,1`) and one is `_` (Italy-093, note "Hgb not available"). | 1 truly missing |
| E5 | 2 patients have no palpebral mask (India-007, Italy-095). | 2 |
| E6 | All patients are adults (19–88 years). The child cut-off of 11 g/dL does not apply to them; the WHO adult cut-offs (women < 12, men < 13 g/dL) do. | — |

### What we changed

| Change | Reason |
| --- | --- |
| Load images with a fallback that strips the broken `iCCP` block (`data.load_rgba`). | Keeps all 187 masks usable without editing the raw files. |
| One mask rule for both styles: a pixel is conjunctiva if it is not transparent and not near-white (`data.conjunctiva_mask`). | Handles both background styles with the same code. |
| Parse decimal commas; treat `_` as missing. | Recovers 15 Hb values. |
| Mark 3 patients as not usable (no Hb, or no mask). | **215 usable patients**. |
| Store two labels: `anemic_who_adult` (used for evaluation) and `anemic_hb_lt11` (for comparison). | Correct clinical label for adults, while showing how the child cut-off would behave. |

Usable patients: India 94 (67 anemic by WHO adult cut-offs), Italy 121 (23 anemic).

---

## C. Roboflow "anemia detection v1"

Checked, then left out (decision D3). It holds 519 JPGs at 227 × 227: 173 source photos from Italy and India, each exported 3 times with flips, rotations and brightness changes of up to ±50%. Its train, validation and test sets do not share source photos. One image appears under two IDs (`51_normal_italia` = `89_normal_india`). It has no Hb values or masks, and its patients are very likely the same as in Eyes-defy-anemia.

---

## Risks carried into modelling

1. **Small dataset**: 512 photos, test set of 77. One wrong prediction moves test recall by about 2 percentage points. We will report confidence intervals.
2. **Colour spread from cameras and lighting (G8)** is larger than the anemic vs non-anemic colour difference (G9). Strong colour augmentation would wipe out the signal, so augmentation will use geometry and mild brightness only.
3. **No Hb, age or sex for the Ghana data**: checks by age and sex, and Hb regression, can only be done on Eyes-defy-anemia (adults, Italy and India).
4. **Cut-out input**: the model sees only the cut-out conjunctiva. The app must give it the same kind of input (decision D5: the health worker crops in the app).
