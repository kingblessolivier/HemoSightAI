# 03 — Model choice, training and final results

This report covers notebook `03_model_selection_and_training.ipynb` (choosing and training the CNN) and notebook `04_final_evaluation.ipynb` (the single use of the Ghana test set). Robustness, external test, speed and app results are in `docs/05_test_report.md`.

**Short version.** A fine-tuned MobileNetV2 was chosen by a rule fixed in advance. It reached anemic recall 0.81 on the validation set at the chosen threshold. **On the locked test set it did not meet the project targets.** Recall was 0.64 against a target of 0.80, and F1 was 0.64, below the 0.74 of the naive "always anemic" baseline. AUROC was 0.61, no better than the colour baseline (0.62). The test confidence intervals are wide (77 photos). On adult photos from Italy and India that the model never saw, it ranked anemic patients well (AUROC 0.82). So it learned a real pallor signal, but the signal in the Ghana data is weak and noisy.

## 1. Setup (decisions D11, D13–D15)

| Item | Value |
| --- | --- |
| Data | Ghana conjunctiva cut-outs, near-duplicate groups kept together: train 356 / validation 79 / test 77 unique photos |
| Input | 128 × 384 letter-box of the cut-out, ImageNet normalisation (D14) |
| Backbones | torchvision MobileNetV2 and EfficientNet-B0, ImageNet weights |
| Fine-tuning | last 4 blocks + new head (dropout 0.3, 1 logit); frozen BatchNorm kept in eval mode |
| Optimiser | AdamW, OneCycle, lr 1e-3 (head) / 2e-4 (backbone), weight decay 1e-4, 20 epochs, batch 32 |
| Loss | BCE with `pos_weight` = non-anemic / anemic |
| Augmentation | flips, ±10° rotation, ±5% shift, 0.9–1.1 scale, ±10% brightness; no hue or saturation (D15) |
| Prediction | mean of 4 flips (test-time augmentation, TTA) |
| Hardware | laptop CPU only |

## 2. Choosing the backbone (5-fold grouped CV on train)

Rule fixed before running: choose EfficientNet-B0 only if its out-of-fold AUROC beats MobileNetV2 by more than the larger fold-to-fold standard deviation; otherwise choose the smaller, faster MobileNetV2.

| Model (out-of-fold on train, threshold 0.5) | Recall | Precision | F1 | Specificity | AUROC (95% CI) | Fold SD |
| --- | --- | --- | --- | --- | --- | --- |
| Naive "always anemic" | 1.000 | 0.553 | 0.712 | 0.000 | – | – |
| Logistic regression, mean RGB | 0.635 | 0.648 | 0.641 | 0.572 | 0.636 | – |
| Frozen MobileNetV2 + logistic regression | 0.624 | 0.624 | 0.624 | 0.535 | 0.624 | – |
| **MobileNetV2 fine-tuned** | 0.726 | 0.671 | 0.698 | 0.560 | 0.683 (0.63–0.74) | 0.115 |
| EfficientNet-B0 fine-tuned | 0.655 | 0.690 | 0.672 | 0.635 | 0.706 (0.65–0.76) | 0.055 |

Gap 0.023 < 0.115, so **MobileNetV2** (2.2 M parameters; 31.5 min for 5-fold CV vs 38.9 min).

## 3. Final training and threshold

MobileNetV2 was retrained on all 356 training photos. The epoch with the best validation AUROC (epoch 11 of 20) was kept. The threshold is the highest one with anemic recall ≥ 0.80 on validation: **0.463**. It is stored in `models/model_card.json` and shipped to the phone in `mobile/assets/model/model_meta.json`.

| Validation (79 photos) | Threshold | Recall (95% CI) | Precision | F1 (95% CI) | Specificity | AUROC (95% CI) |
| --- | --- | --- | --- | --- | --- | --- |
| **Main model** | 0.463 | 0.812 (0.70–0.91) | 0.722 | 0.765 (0.67–0.85) | 0.516 | 0.696 (0.58–0.81) |
| Main model | 0.5 | 0.771 | 0.725 | 0.747 | 0.548 | 0.696 |
| Naive | – | 1.000 | 0.608 | 0.756 | 0.000 | – |
| LR mean RGB (threshold from CV) | 0.448 | 0.792 | 0.655 | 0.717 | 0.355 | 0.634 |
| Frozen MobileNetV2 + LR (threshold from CV) | 0.220 | 0.875 | 0.724 | 0.792 | 0.484 | 0.739 |

Two findings from validation, recorded before the test set was opened:

1. **The frozen-feature baseline scored better than the fine-tuned model on validation** (AUROC 0.74 vs 0.70), while in CV it was the other way round (0.62 vs 0.68). With 79 photos the intervals overlap fully; we kept the rule-based choice and did not switch models on validation results.
2. **Epoch selection inflated the un-flipped score.** Without TTA the kept epoch scores 0.73 on validation (the curve in `03_final_training.png`). The vertically flipped views score 0.62–0.64, and the 4-flip mean 0.696. The epoch was picked by un-flipped validation AUROC on these same 79 photos, so the un-flipped number is optimistic. The 4-flip number agrees with the independent CV estimate (0.683). We kept the pre-registered 4-flip TTA rather than tune it on validation.

## 4. Test set (used once, notebook 04)

All models at the thresholds fixed in notebooks 02 and 03. 77 photos, 45 anemic.

| Test set | Threshold | Recall (95% CI) | Specificity (95% CI) | Precision | F1 (95% CI) | AUROC (95% CI) |
| --- | --- | --- | --- | --- | --- | --- |
| Naive "always anemic" | – | 1.000 | 0.000 | 0.584 | **0.738** | – |
| LR mean RGB | 0.448 | 0.689 (0.55–0.81) | 0.344 (0.17–0.51) | 0.596 | 0.639 (0.52–0.74) | **0.622** (0.49–0.74) |
| Frozen MobileNetV2 + LR | 0.220 | **0.778** (0.64–0.90) | 0.344 (0.19–0.52) | 0.625 | 0.693 (0.58–0.79) | 0.588 (0.45–0.72) |
| **Main model** | 0.463 | 0.644 (0.50–0.78) | **0.469** (0.30–0.66) | **0.630** | 0.637 (0.51–0.74) | 0.611 (0.48–0.74) |

Against the project targets:

| Target | Result | Met? |
| --- | --- | --- |
| Anemic recall ≥ 0.80 | 0.64 (CI 0.50–0.78) | **No** |
| F1 better than both baselines | 0.64 vs naive 0.74 and LR-RGB 0.64 | **No** |
| Under 3 s per photo on CPU | 0.55 s median, full phone photo + box (laptop) | Yes |

Errors by sub-collection: almost all mistakes come from the two large sub-collections (`Anemic`: 15 of 40 missed; `Non-Anemic`: 16 of 29 false alarms). Errors are spread evenly over dark, medium and bright photos (`04_errors.png`, kept out of git because it shows photos).

## 5. External test: adults, Italy and India (Eyes-defy-anemia)

215 adults, lab Hb, WHO adult labels (D12); a different population, camera and light. Never used for any choice.

| Cut-out | AUROC (95% CI) | Spearman(score, Hb) | Recall at 0.463 | Specificity at 0.463 |
| --- | --- | --- | --- | --- |
| Hand-drawn masks | **0.815** (0.76–0.87) | −0.50 | 0.01 | 0.99 |
| App segmentation (box + Otsu + band) | 0.646 (0.57–0.72) | −0.36 | 0.16 | 0.99 |

- The model **ranks** anemic adults well when the cut-out is clean (AUROC 0.82, and 0.82 also for the child cut-off Hb < 11). The score falls as Hb rises.
- The **threshold does not transfer**: almost all Eyes-defy scores are below 0.463 (anemic median 0.18, non-anemic 0.06), so nearly no one is referred. Scores depend on camera and light, and these photos come from a macro lens with its own LED.
- The app's automatic cut-out costs a lot (AUROC 0.82 → 0.65). This is the biggest engineering gap (see `docs/04_api.md`).
- By country: AUROC 0.63 India, 0.87 Italy. By sex: 0.79 women, 0.83 men. By age: 0.74 (19–40), 0.90 (41–60), 0.78 (61+).

## 6. What this means and what to do next

- **The model is not ready for real screening.** In the app, About and every result screen say "screening aid, not a diagnosis". The supervisor dashboard shows the blood-test confirmation rate so field performance is visible.
- **Why the Ghana results are weak:** only 512 unique photos; within-class colour varies more than between classes (finding in `01_data_quality_log.md`); and a 79-photo validation set is too small to choose epochs and thresholds reliably.
- **Most promising next steps**, in order:
  1. Train on Ghana + Eyes-defy together with Hb as a second (regression) target. Eyes-defy carries a clear signal.
  2. Calibrate the threshold per phone/camera with a few blood-tested children, instead of reusing the Ghana threshold.
  3. Replace the colour-threshold segmentation with a small segmentation model trained on the Eyes-defy masks.
  4. Collect a Rwandan validation set with blood tests (needs ethics approval).
- **Hb regression (stretch goal):** not done. The Ghana data has no Hb; Eyes-defy (adults only) is the only Hb source. Step 1 above covers it.
