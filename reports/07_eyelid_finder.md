# Automatic eyelid selection (eyelid finder)

The health worker no longer has to draw a box. A small model finds the inner lower eyelid (palpebral conjunctiva) in the photo, shows it, and the worker confirms it or draws a box instead. On 43 held-out photos it found the eyelid every time, with 0.73 overlap (IoU) with the hand tracing, against 0.35 for the old box-plus-reddest-region method.

## Why a second dataset

CP-AnemiC only contains hand-made cut-outs, so it cannot teach where the eyelid is in a full photo. Eyes-defy-anemia (India and Italy, CC BY 4.0) has, for each person, the full eye photo and the hand-traced palpebral conjunctiva. It is used only to train the eyelid finder. The anemia model is unchanged and still trained on CP-AnemiC alone.

## Data

| Item | Value |
| --- | --- |
| People (one photo each) | 218 folders, 215 usable |
| Dropped | India-7 and Italy-95 (no palpebral mask), India-2 (mask does not match photo) |
| Mask rule | alpha > 128 and not near-white (some cut-outs have a white background) |
| Alignment check | mean pixel difference inside the mask ≤ 15 (median 0.35) |
| Split, by person | 150 train, 22 validation, 43 test |

## Model

- MobileNetV2 encoder (ImageNet weights) with a small U-Net decoder: 2.3 M parameters, 9 MB ONNX, 320 × 320 input.
- Loss: binary cross-entropy + Dice. 60 epochs, AdamW, one-cycle schedule, CPU, about 45 minutes.
- Each training view is either the whole photo (random crop 60–100%) or a zoomed crop around the eyelid, rotated ±25°, mirrored, with small colour changes.
- In the apps it runs twice: on the whole photo, then on a crop around what it found (25% margin) for a sharper outline. Below 0.6 confidence, or if nothing is found, the app asks the worker to draw a box.
- Best validation IoU 0.709 (epoch 50).

## Test results (43 people never seen in training)

| Country | Found | IoU, finder | IoU, old box + reddest region |
| --- | --- | --- | --- |
| India (19) | 100% | 0.714 | 0.298 |
| Italy (24) | 100% | 0.748 | 0.393 |
| All (43) | 100% | 0.733 (median 0.775) | 0.351 |

- 2 of 43 photos scored IoU below 0.5.
- Time: 0.29 s per photo on a laptop CPU (two passes).
- Effect on the screening result: the final anemia model scored the hand cut-out and the automatic cut-out of each test photo. Mean score difference 0.040 (median 0.030, max 0.141). Same refer / not-refer decision on 88% (38 of 43). These are adults, so only agreement is measured, not accuracy.

## In the apps

- Python (`hemosight.inference.Predictor`): finds the eyelid automatically; with a drawn box it searches inside the box and falls back to the reddest region. New problem code `eyelid_not_found`.
- Streamlit: automatic by default; "Draw the box myself" is a switch.
- Phone (Flutter, v1.1.0): the eyelid screen scans the photo, highlights the eyelid with its confidence, and offers Check now or Draw a box. The result screen shows the eyelid the app checked (memory only, never saved). The Dart port gives the same masks as Python (IoU 1.000 on 6 test photos); all 14 Dart tests pass.

## Decisions

| # | Date | Decision | Reason |
| --- | --- | --- | --- |
| 20 | 2026-12-22 | Use Eyes-defy-anemia only to train an eyelid finder | CP-AnemiC has no full photos; Eyes-defy has full photos with hand-traced eyelids under CC BY 4.0 |
| 21 | 2026-12-22 | Two-pass MobileNetV2 U-Net, worker confirms the result | Small enough for phones (9 MB, 0.3 s); the confirm step keeps a human check |
| 22 | 2026-12-22 | Keep the drawn box as a fallback | The finder can miss on unusual photos; the box path still works offline |
