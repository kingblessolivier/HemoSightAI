# 02 · Baseline report

**Stage:** Baseline model (Class 3 deliverable).
**Notebook:** [notebooks/02_baselines.ipynb](../notebooks/02_baselines.ipynb) (built from `notebooks/_build_02.py`)
**Code:** [src/hemosight/metrics.py](../src/hemosight/metrics.py), [preprocess.py](../src/hemosight/preprocess.py), [models.py](../src/hemosight/models.py)
**Outputs:** `reports/02_baseline_metrics.json`, `reports/figures/02_baselines_val.png`, `reports/figures/02_confusion_val.png`
**Date:** 2026-12-15

## What we did

We trained three reference models on the Ghana training set (356 photos, 197 anemic) and scored them two ways:
- **5-fold cross-validation on the training set**, with folds grouped by near-duplicate group and stratified by label. Every training photo is scored by a model that did not see it.
- **The validation set** (79 photos, 48 anemic).

**The test set was not used** (decision D13). All models, baselines included, will be scored on it together, once, in the final evaluation.

| Model | Input | Learning |
|---|---|---|
| Naive | nothing | Always says "anemic" |
| Logistic regression, mean RGB | Mean R, G, B of conjunctiva pixels (background excluded) | Standardised features, balanced class weights |
| Logistic regression, colour ratios (exploratory) | R/(R+G+B), G/(R+G+B), R/G | Same as above |
| First CNN | MobileNetV2 pretrained on ImageNet, **not trained**, used as a feature extractor (1,280 features per photo) | Logistic regression on the features (C = 0.1) |

**Image preparation for the CNN** (`preprocess.prepare_conjunctiva`, shared with the app): crop to the conjunctiva, turn the long side horizontal, black background, letter-box to 128 × 384 pixels, ImageNet normalisation.

## Results at threshold 0.5

Anemic = positive class. Recall = share of anemic children caught.

**Cross-validation on train (n = 356)**

| Model | Recall | Precision | F1 | Specificity | Accuracy | AUROC |
|---|---|---|---|---|---|---|
| Naive (always anemic) | 1.000 | 0.553 | **0.712** | 0.000 | 0.553 | — |
| LogReg mean RGB | 0.635 | 0.648 | 0.641 | 0.572 | 0.607 | **0.636** |
| LogReg colour ratios | 0.665 | 0.609 | 0.636 | 0.472 | 0.579 | 0.615 |
| MobileNetV2 frozen + LogReg | 0.624 | 0.624 | 0.624 | 0.535 | 0.584 | 0.624 |

**Validation (n = 79), with 95% bootstrap intervals**

| Model | TP | FN | FP | TN | Recall | Precision | F1 | Specificity | AUROC |
|---|---|---|---|---|---|---|---|---|---|
| Naive (always anemic) | 48 | 0 | 31 | 0 | 1.000 | 0.608 | **0.756** | 0.000 | — |
| LogReg mean RGB | 32 | 16 | 12 | 19 | 0.667 (0.53–0.79) | 0.727 | 0.696 (0.58–0.79) | 0.613 | 0.634 (0.51–0.76) |
| LogReg colour ratios | 26 | 22 | 17 | 14 | 0.542 (0.40–0.68) | 0.605 | 0.571 (0.44–0.68) | 0.452 | 0.518 (0.39–0.64) |
| MobileNetV2 frozen + LogReg | 34 | 14 | 12 | 19 | 0.708 (0.57–0.83) | 0.739 | 0.723 (0.61–0.81) | 0.613 | **0.739** (0.62–0.84) |

## Results at a threshold set for recall ≥ 0.80

The project target is anemic recall ≥ 0.80. For each model, the threshold was chosen on its **cross-validation** probabilities, then applied unchanged to validation.

| Model | Threshold | Recall | Precision | F1 | Specificity |
|---|---|---|---|---|---|
| Naive (always anemic) | — | 1.000 | 0.608 | 0.756 | 0.000 |
| LogReg mean RGB | 0.448 | 0.792 | 0.655 | 0.717 | 0.355 |
| LogReg colour ratios | 0.429 | 0.771 | 0.597 | 0.673 | 0.194 |
| MobileNetV2 frozen + LogReg | 0.220 | **0.875** | **0.724** | **0.792** | 0.484 |

## What the results tell us

1. **Eyelid colour carries a signal, but a weak one.** The mean-RGB model ranks an anemic photo above a non-anemic one about 64% of the time (AUROC 0.636 in CV; 0.5 = chance). This agrees with the data-quality finding that lighting and camera differences are larger than the anemia colour difference (G8, G9).
2. **Colour ratios did not help** (AUROC 0.615 in CV, 0.518 on validation). Removing brightness also removed part of the signal, so we keep raw colour.
3. **The naive model is a hard bar on F1.** Because 55–61% of photos are anemic, "always anemic" gets F1 = 0.71–0.76 while catching every child and clearing none. A useful model must beat that F1 **and** clear some healthy children (specificity > 0). Accuracy alone is misleading here, as the project guide warned.
4. **The untrained CNN is not clearly better than colour.** On validation it looks better (AUROC 0.739 vs 0.634), but in cross-validation, which uses 4.5 times more photos and is less noisy, it is no better (0.624 vs 0.636). The confidence intervals overlap widely.
5. **With the recall ≥ 0.80 threshold, the frozen CNN is the only model that beats the naive F1 on validation** (0.792 vs 0.756) while still clearing about half of the non-anemic children (specificity 0.48). The mean-RGB model meets recall 0.79 but its F1 (0.717) stays below naive.

## Bar for the main model (notebook 03)

The fine-tuned CNN must, on the same data:
- reach **anemic recall ≥ 0.80** at a threshold chosen on validation;
- have **F1 above the naive baseline** (0.756 on validation, 0.712 in CV) and above the colour baseline;
- have **AUROC clearly above 0.636** (the colour model in CV).

## Limits of this report

- Validation has only 79 photos, so intervals are wide (recall ± about 0.13).
- No test-set numbers yet, by design (decision D13).
- The CNN here was not fine-tuned and saw no augmentation. It only shows what generic ImageNet features capture.
