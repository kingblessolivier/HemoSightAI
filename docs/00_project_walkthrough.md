# HemoSight AI: how we built it, from dataset to API

A walkthrough of every stage, written so any team member can explain the project end to end. The live, commentable version is the Claude Doc "HemoSight AI: how we built it, from dataset to API". Decision numbers (D1, D2 …) refer to [decisions_log.md](decisions_log.md).

## 1. What we are building and the targets

HemoSight AI tells a community health worker, from one photo of a child's inner lower eyelid (the palpebral conjunctiva), whether the child is likely anemic and should get a blood test. It screens; it never diagnoses. The children are 6 to 59 months old, and a child is anemic when haemoglobin (Hb) is below 11 g/dL.

The tool answers one of two things: **"Likely anemic, refer for a blood test"** or **"Likely not anemic"**.

| Target from the project guide | What it means for us |
| --- | --- |
| Recall ≥ 0.80 on anemic children | Missing a sick child is the worst error, so we tune for catching anemic children first. |
| F1 better than both baselines | The deep model must beat simple methods, or it is not worth its cost. |
| MobileNetV2 or EfficientNet-B0, CPU only, under 3 s per photo | It must run on a cheap phone or laptop with no GPU. |
| English and Kinyarwanda | Health workers use the language they prefer. |
| No photos kept | Photos are deleted right after the prediction. |
| Results by age and sex | We must show the model is fair across groups. |

## 2. Downloading the datasets

We use two public datasets: the Ghana conjunctiva set for training and testing, and Eyes-defy-anemia (Italy and India) as an outside check. The dataset the project guide expected, CP-AnemiC, no longer exists online.

**What happened to CP-AnemiC.** On 2026-12-15 both versions on Mendeley (`m53vz6b7fx` v1 and v2) showed "removed at the authors' request", and so did the Ghana palm and fingernail sets. We could not use it (D1).

**What we searched for instead.** Open, labelled photos of the conjunctiva, ideally of African children, with a licence that allows study use.

| Dataset | Where from | What it holds | Licence | Our use |
| --- | --- | --- | --- | --- |
| Ghana conjunctiva (`nt7r8hv2pz` v1) | Mendeley Data, Appiahene, Asare and Donkoh (2022) | 4,262 PNG cut-outs of children's conjunctiva from 10 hospitals in Ghana, labelled in the file name. No Hb, age or sex. | CC BY 4.0 | Train, validate, test (D1) |
| Eyes-defy-anemia | IEEE DataPort, Dimauro et al. (2022); Kaggle mirror `harshwardhanfartale/eyes-defy-anemia`, v1 | 218 adults (Italy 123, India 95): full eye photo, hand-drawn mask, lab Hb, age, sex | CC BY 4.0 | External test, age/sex checks, segmentation check (D2) |
| Roboflow "anemia detection v1" | Roboflow Universe | 519 small JPGs, already flipped and brightened by up to ±50% | — | **Not used** (D3) |

**Why we dropped the Roboflow set.** It is almost certainly the same Italy and India patients as Eyes-defy, resized and pre-augmented. Using both would put one patient in two places, and the brightness changes destroy the colour signal we measure.

**Where the files live.** All raw data sits in `data/raw/` under fixed folder names and is never edited (D7). Raw data, images and model weights are kept out of git because the licences forbid re-sharing the images (D6).

## 3. Preparation and cleaning

Cleaning turned 4,262 Ghana files into 512 distinct photos, grouped so that no photo can sit in both training and test. Raw files were never edited: every change is code in `src/hemosight/data.py`, run by `notebooks/01_data_cleaning_and_split.ipynb`.

```
4,262 files  ->  514 distinct photos  ->  512 photos  ->  472 groups
   (remove rotated/flipped copies)  (drop 1 photo with two labels)  (group 48 near-duplicate pairs)
```

**What we checked.** That every file opens; file types and sizes; byte-identical files; rotated or flipped copies; one photo under two names; near-duplicates; one photo with two labels; very small cut-outs; colour differences between groups.

**What we found and changed.**

1. **Most files are copies.** The authors rotated and flipped each photo to grow the set from 710 to 4,260. We kept one file per photo: 514 photos, 291 anemic and 223 not (D8).
2. **Some photos are saved under two names**, for example `Anemic-015` = `Anemic-001FV`. Caught by the next step.
3. **Near-duplicates.** A perceptual hash (dHash) failed: every cut-out is a similar crescent, so 22,896 pairs of different photos looked identical. Our own check: each photo shrunk to a 64 × 16 colour thumbnail, compared over 4 flips, cut-off 6.0. This found 48 pairs, which we **grouped, not deleted** (D9). 514 photos became 472 groups.
4. **One photo has both labels**: `Anemic-203.png` and `Non-Anemic-203.png`. Both removed (D10). 512 photos remain.
5. **38 very small cut-outs** (under 2,000 pixels) were kept but flagged.

**Eyes-defy fixes.** 187 masks have a broken colour-profile block, loaded with a fallback that strips it. Two mask background styles, handled by one rule. 15 Hb values use a decimal comma (`15,1`). 3 patients had no Hb or no mask, leaving **215 usable patients**.

**Labels.** Ghana labels come from the file name. Eyes-defy patients are adults, so we use WHO adult cut-offs (women < 12, men < 13 g/dL) and keep Hb < 11 only for comparison (D12).

## 4. Exploratory data analysis (EDA)

The colour difference between anemic and healthy eyelids is real but small; differences between cameras and lighting are much bigger.

| What we looked at | What we saw | What we did about it |
| --- | --- | --- |
| Class balance | 57% anemic after removing copies. Always saying "anemic" is ~58% accurate on our test set. | Judge models by recall, F1 and AUROC, never accuracy alone. |
| Colour inside each class | Pale pink, orange, purple and dark brown cut-outs appear in **both** classes (phones, light, white balance). | No hue/saturation/contrast augmentation; only flips, small rotations, ±10% brightness (D15). |
| Colour between classes | Median mean red 199 healthy vs 188 anemic; green and blue overlap. Dark photos equally common (24% vs 20%). | Expect a weak signal; a colour-only baseline sets the bar. |
| Shape of the cut-outs | Long thin crescents; ~74% of each image is background. | Rotate long side horizontal, 128 × 384 canvas (D14). |
| Sub-collections | Five folders with similar colour ranges. | Treated as one dataset. |
| Eyes-defy patients | 215 adults aged 19–88. India 94 (67 anemic), Italy 121 (23 anemic). | Age/sex checks and outside test. |
| Dataset size | 512 photos. In a 77-photo test set one wrong answer moves recall ~2 points. | Report 95% confidence intervals. |

Plots are in `reports/figures/01_*.png`. Some show dataset photos, so they stay out of git and out of anything we share (D6).

## 5. Splitting the data without leakage

We split the 472 groups, not the photos, 70/15/15, keeping the anemic share similar (seed 42, D11).

| Set | Photos | Anemic | Anemic share | Used for |
| --- | --- | --- | --- | --- |
| Train | 356 | 197 | 55.3% | Fitting models; 5-fold grouped cross-validation |
| Validation | 79 | 48 | 60.8% | Choosing the epoch and the threshold |
| Test | 77 | 45 | 58.4% | Scored **once**, at the very end |

**Why the test set is locked.** Looking at test results and changing something makes the final number optimistic. All models were scored on the test set together, once, after every choice was fixed (D13).

## 6. Baseline models

Eyelid colour alone ranks an anemic photo above a healthy one ~64% of the time (AUROC 0.636); the CNN has to beat that. Notebook `02_baselines.ipynb`; report [02_baseline_report.md](02_baseline_report.md).

| Baseline | What it looks at | How it learns |
| --- | --- | --- |
| Naive | Nothing | Always says "anemic" |
| Logistic regression, mean RGB | Average R, G, B of eyelid pixels | Logistic regression, balanced class weights |
| Logistic regression, colour ratios | R/(R+G+B), G/(R+G+B), R/G | Same |
| Frozen CNN | ImageNet MobileNetV2, **not** retrained; 1,280 features | Logistic regression on those features |

5-fold CV on 356 training photos, threshold 0.5:

| Baseline | Recall | F1 | Specificity | AUROC |
| --- | --- | --- | --- | --- |
| Naive | 1.000 | **0.712** | 0.000 | — |
| Mean RGB | 0.635 | 0.641 | 0.572 | **0.636** |
| Colour ratios | 0.665 | 0.636 | 0.472 | 0.615 |
| Frozen MobileNetV2 | 0.624 | 0.624 | 0.535 | 0.624 |

**Lessons.** The naive model gets the best F1 only because most photos are anemic, so F1 is always read next to specificity. An untrained CNN is not better than plain colour. **The bar:** recall ≥ 0.80, F1 above naive, AUROC clearly above 0.636.

## 7. Choosing the algorithm and training the model

We fine-tuned MobileNetV2 (2.2 M parameters) in PyTorch on CPU, chosen over EfficientNet-B0 by a rule written down before the run. Notebook `03_model_selection_and_training.ipynb`; report [03_model_report.md](03_model_report.md).

- **PyTorch + torchvision, CPU build** (D4).
- **Input:** cut-out, long side horizontal, black background, 128 × 384, ImageNet normalisation (D14). The same function is used in training, the API and the phone.
- **Augmentation:** flips, rotation ≤ 10°, 5% shift, 0.9–1.1 scale, ±10% brightness. No colour changes (D15).

| Item | Value |
| --- | --- |
| Retrained | Last 4 backbone blocks + new head (dropout 0.3, one output) |
| Optimiser | AdamW, OneCycle; LR 1e-3 head, 2e-4 backbone; weight decay 1e-4 |
| Length | 20 epochs, batch 32 |
| Loss | Class-weighted binary cross-entropy |
| Prediction | Mean over 4 flips (test-time augmentation) |

**Backbone rule:** take EfficientNet-B0 only if its CV AUROC beats MobileNetV2 by more than the fold-to-fold spread.

| Fine-tuned (5-fold CV) | Recall | F1 | Specificity | AUROC | Fold spread |
| --- | --- | --- | --- | --- | --- |
| **MobileNetV2** | 0.726 | 0.698 | 0.560 | 0.683 | 0.115 |
| EfficientNet-B0 | 0.655 | 0.672 | 0.635 | 0.706 | 0.055 |

Gap 0.023 < spread 0.115, so MobileNetV2 won (also faster: 31.5 vs 38.9 min).

**Threshold.** Retrained on all 356 photos; best validation epoch 11 of 20 kept. Highest threshold that still catches ≥ 80% of anemic validation children: **0.463** (validation recall 0.81, F1 0.77, specificity 0.52, AUROC 0.70).

**Cutting out the eyelid from a real photo** (D5). The worker draws a box; code finds the pink tissue. Measured on 215 Eyes-defy photos (`scripts/eval_segmentation.py`):

| Version | Median IoU vs hand masks | Speed |
| --- | --- | --- |
| Whole red region (GrabCut) | 0.29 | ~0.9 s |
| GrabCut + lower band (D16) | 0.44 | ~0.9 s |
| **Redness threshold + lower band + largest piece (D17, D21)** | **0.51** | ~7 ms |

## 8. Final evaluation: what the test set says

On the locked test set the model **did not meet the targets**: recall 0.64 against 0.80, and F1 0.64 against the naive baseline's 0.74. We report this as it is (D23). Notebook `04_final_evaluation.ipynb`.

| Test set (77 photos, 45 anemic) | Recall (95% CI) | Specificity | F1 | AUROC |
| --- | --- | --- | --- | --- |
| Naive | 1.000 | 0.000 | **0.738** | — |
| Mean RGB | 0.689 (0.55–0.81) | 0.344 | 0.639 | **0.622** |
| Frozen MobileNetV2 | **0.778** (0.64–0.90) | 0.344 | 0.693 | 0.588 |
| **Our model** (0.463) | 0.644 (0.50–0.78) | **0.469** | 0.637 | 0.611 |

| Project target | Result | Met? |
| --- | --- | --- |
| Recall ≥ 0.80 | 0.64 | No |
| F1 above both baselines | 0.64 vs 0.74 and 0.64 | No |
| Under 3 s per photo on CPU | 0.55 s median | Yes |

**Outside test.** On 215 unseen adults with hand-drawn cut-outs: AUROC 0.82, and the score fell as Hb rose — a real pallor signal. But the threshold does not travel (nearly all scores below 0.463 on another camera), and the app's automatic cut-out drops AUROC to 0.65.

**By age and sex** (Eyes-defy): women 0.79, men 0.83; ages 19–40 0.74, 41–60 0.90, 61+ 0.78. By country: India 0.63, Italy 0.87.

**Next steps:** train on Ghana + Eyes-defy with Hb as a second target; calibrate the threshold per phone; train a small segmentation model; collect a Rwandan validation set (ethics approval).

## 9. From model to API and phone

The model is wrapped in a **Django web app with a JSON API** (`app/`), using the same code in `src/hemosight/inference.py` and `segment.py`. Django is the reference; the phone must match it (D18, D22). Details: [04_api.md](04_api.md).

1. **Read** into memory only (10 MB), EXIF-upright.
2. **Crop** to the worker's box, shrink to ≤ 1,600 px.
3. **Quality checks:** box too small, too dark, too bright, blurry → "take it again".
4. **Cut out** the conjunctiva (CIELAB a*, Otsu, clean-up, lower band) → no conjunctiva / not red tissue checks.
5. **Model:** 128 × 384, 4 flips averaged.
6. **Decide:** score ≥ 0.463 → refer.
7. **Forget:** nothing written to disk, database or log.

| Quality check | Rule |
| --- | --- |
| `box_too_small` | shorter side < 60 px |
| `too_dark` | mean brightness < 45/255 |
| `too_bright` | > 25% pixels white |
| `blurry` | Laplacian variance < 5.0 (400 px copy) |
| `no_conjunctiva` | red region < 4% of box |
| `not_red_tissue` | mean a* < 140 |

```bash
curl -F photo=@eyelid.jpg -F crop_x=820 -F crop_y=1310 -F crop_w=900 -F crop_h=420 http://127.0.0.1:8000/api/predict
```

Answer: `ok`, `label`, `probability_anemic`, `threshold`, `problems`, `advice` and `note` in English and Kinyarwanda, `elapsed_ms`. `GET /api/health` confirms the model is loaded. No database, no names; tests in `manage.py test screening`.

**Offline phone app:** `scripts/export_onnx.py` exports to ONNX; the Flutter app re-implements cut-out and checks in Dart with a parity test (D22); data stays on the phone; supervisors get PDF/CSV reports.

## 10. Where things live and how to rerun

| Path | What it holds |
| --- | --- |
| `data/raw/` | Downloaded datasets, never committed |
| `data/processed/` | Cleaned tables and split |
| `src/hemosight/` | Shared code |
| `notebooks/01–04` | Cleaning/split, baselines, training, final evaluation |
| `models/` | Model card with threshold (weights not committed) |
| `reports/` | Metrics and figures |
| `app/` | Django web app and API |
| `mobile/` | Offline Flutter app |
| `scripts/` | ONNX export, segmentation test, parity, locations |
| `docs/` | All reports and the decisions log |

1. `python -m venv .venv`, install CPU torch, `pip install -r requirements.txt`.
2. Download both datasets into `data/raw/` (README folder names).
3. Run notebooks 01 → 04.
4. `cd app && ../.venv/Scripts/python manage.py runserver 0.0.0.0:8000`.
5. `scripts/export_onnx.py`, then `cd mobile && flutter test && flutter build apk --release --split-per-abi`.

**Team rules:** never share dataset photos or figures showing them; never tune on the test set; log every choice; Kinyarwanda texts need native-speaker review.

### Glossary

| Term | Meaning |
| --- | --- |
| Conjunctiva | Pink inner lining of the eyelid; pale when Hb is low |
| Hb | Hemoglobin; children 6–59 months anemic below 11 g/dL |
| Recall | Share of anemic children caught |
| Specificity | Share of non-anemic children correctly cleared |
| Precision | Share of referred children who are anemic |
| F1 | Balance of precision and recall |
| AUROC | Ranking quality at any threshold (0.5 chance, 1 perfect) |
| Threshold | Score above which the tool refers (0.463) |
| Baseline | Simple model the real one must beat |
| Transfer learning | Starting from an ImageNet-trained network |
| Augmentation | Random training-photo changes so the model generalises |
| Segmentation | Finding which pixels are conjunctiva |
| IoU | Mask overlap (0 none, 1 identical) |
| Group split | Near-copies kept in one split |
| ONNX | Portable model format for the phone |
| API | Web address that takes a photo and returns JSON |
