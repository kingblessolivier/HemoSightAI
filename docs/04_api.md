# 04 — Web app and API

This document describes the HemoSight web app (Django) and its JSON API: what a request goes through, the quality checks, the fields of the answer, privacy, and how to run it. Code: `app/` (Django project), `src/hemosight/inference.py` (prediction), `src/hemosight/segment.py` (cut-out and quality checks).

## 1. Screens

| URL | Screen | Notes |
| --- | --- | --- |
| `/` | Upload page | Photo guide (how to pull the lower eyelid down, light, distance), file input that opens the camera on phones, crop box drawn with a finger or mouse. The result appears on the same page, with advice in English and Kinyarwanda shown together (the Kinyarwanda text is marked `lang="rw"` for screen readers). |
| `/check` | Result page (fallback) | Used when JavaScript is off: the form posts here and the server renders the result. No crop box in this case: the whole photo is treated as the box. |
| `/about` | About page | What the tool does and does not do, the data it was trained on, the measured accuracy (read from `reports/04_final_metrics.json`), and its limits. |
| `/api/predict` | JSON API | See section 3. |
| `/api/health` | Health check | `{"status": "ok", "model": ..., "threshold": ...}`. Loads the model if it is not loaded yet. |

## 2. What happens to a photo

1. **Read.** The file is read into memory only (`FILE_UPLOAD_HANDLERS` is set to the memory handler; files over 10 MB are refused). EXIF rotation is applied so the photo is upright.
2. **Ready cut-out?** If more than 5% of the image is transparent, it is treated as a cut-out like the training data and goes straight to step 6.
3. **Crop.** Otherwise the box `(crop_x, crop_y, crop_w, crop_h)`, in the photo's own pixels after EXIF rotation, is cut out. The browser sends it in those units. Then the crop is shrunk to at most 1600 px on the long side.
4. **Quality checks, before segmentation:** box too small, too dark, too bright, blurry. Any problem gives a "retake" answer and the photo is not scored.
5. **Segmentation** (decisions D5, D16, D17), on a copy at most 400 px wide:
   - redness map (a* channel of CIELAB, 5 × 5 Gaussian blur), Otsu threshold;
   - opening (5 × 5), largest connected region, closing (9 × 9);
   - **palpebral band:** in each column only the lowest 50% of the red region is kept. This is the strip next to the lid margin that the training cut-outs show. Then only the largest connected piece of the band is kept (D21).
   - Quality checks again with the mask: no conjunctiva found, not red tissue.
6. **Model.** The cut-out is prepared exactly as in training (crop, long side horizontal, black background, 128 × 384, ImageNet normalisation; decision D14). The CNN scores it with test-time augmentation (mean over 4 flips).
7. **Decision.** `probability_anemic ≥ threshold` → "likely anemic, refer for a blood test"; otherwise "likely not anemic". The threshold is chosen on the validation set for anemic recall ≥ 0.80 (see `docs/03_model_report.md`) and stored in `models/model_card.json`.
8. **Forget.** The image bytes go out of scope when the request ends. Nothing is written to disk, to a database (there is none) or to a log.

### Quality checks

| Code | Rule | Calibrated on |
| --- | --- | --- |
| `box_too_small` | shorter side of the box < 60 px | — |
| `too_dark` | mean brightness (HSV value) < 45 of 255 | Ghana and Eyes-defy photos never fall below it |
| `too_bright` | more than 25% of pixels white (≥ 250 in R, G and B) | — |
| `blurry` | variance of the Laplacian < 5.0, measured on a copy at most 400 px wide | 215 Eyes-defy crops: sharp photos 10.3 or more, the same photos blurred (Gaussian σ = 3 px at 400 px) 2.6 or less. No sharp photo flagged, every blurred copy flagged. |
| `no_conjunctiva` | segmented region < 4% of the box | Eyes-defy: smallest share 12% |
| `not_red_tissue` | mean a* of the region < 140 (128 = neutral) | Eyes-defy: lowest 147 |
| `not_an_image` | file cannot be opened as an image | — |

### Segmentation accuracy

Measured with `scripts/eval_segmentation.py` on the 215 usable Eyes-defy photos. The script simulates a worker's box as the hand mask's bounding box plus 15% margin. Results are in `reports/04_segmentation_eval.csv`.

| | GrabCut, whole red region | GrabCut + band (D16) | Otsu + band + largest piece (used, D17, D21) |
| --- | --- | --- | --- |
| Median IoU with the hand palpebral mask | 0.29 | 0.44 | 0.51 |
| Photos with IoU ≥ 0.5 | 7% | 34% | 54% |
| Median colour gap to the hand mask (mean abs. ΔRGB, 0–255) | 17.1 | 13.7 | 10.2 |
| Median time per crop | 0.9 s | 0.9 s | 7 ms |

GrabCut found the whole exposed conjunctiva well (median IoU 0.73 with the hand forniceal + palpebral masks) but did not help once the band is applied, so it was removed. The plain version needs no OpenCV and runs the same way in the offline phone app.

The segmentation finds the exposed conjunctiva well, but the boundary between the palpebral and forniceal parts is still rough. This is the weakest link of the app pipeline. Section 3 of notebook 04 measures what it costs: on Eyes-defy, model AUROC drops from 0.82 with hand masks to 0.65 with the app's cut-out (`docs/03_model_report.md`). A trained segmentation model (e.g. a small U-Net on the Eyes-defy masks) is the natural next step.

## 3. JSON API

### `POST /api/predict`

`multipart/form-data`:

| Field | Required | Meaning |
| --- | --- | --- |
| `photo` | yes | JPEG/PNG image, at most 10 MB. A PNG with a transparent background is treated as a ready cut-out. |
| `crop_x`, `crop_y`, `crop_w`, `crop_h` | no | Box around the inner lower eyelid, in pixels of the upright photo. Without it the whole photo is the box. |

No login and no CSRF token (the endpoint is `csrf_exempt` so other clients can call it; it changes no server state).

Example:

```bash
curl -F photo=@eyelid.jpg -F crop_x=820 -F crop_y=1310 -F crop_w=900 -F crop_h=420 http://127.0.0.1:8000/api/predict
```

Answer (HTTP 200), when the photo is usable:

```json
{
  "ok": true,
  "label": "likely_anemic",
  "probability_anemic": 0.7312,
  "threshold": 0.41,
  "confidence": 0.772,
  "problems": [],
  "problem_messages": [],
  "advice": {"en": "Likely anemic. Refer the child for a blood test (hemoglobin).", "rw": "Birashoboka ko umwana afite amaraso make. ..."},
  "note": {"en": "This is a screening aid, not a diagnosis ...", "rw": "..."},
  "model": "hemosight-mobilenet_v2",
  "elapsed_ms": 412
}
```

(The numbers above are an illustration. The real threshold, 0.463, is in `models/model_card.json`.)

Answer (HTTP 200), when the photo must be taken again:

```json
{
  "ok": false, "label": null, "probability_anemic": null, "confidence": null,
  "problems": ["too_dark"],
  "problem_messages": [{"en": "The photo is too dark. Take it again in daylight.", "rw": "Ifoto yijimye cyane. ..."}],
  "advice": {"en": "...", "rw": "..."}, "note": {...}, "threshold": 0.41, "model": "...", "elapsed_ms": 35
}
```

Answer (HTTP 400): no file or file too large: `{"ok": false, "error": "missing_or_too_large", "detail": "..."}`.

| Field | Meaning |
| --- | --- |
| `ok` | `true` if the photo was scored; `false` if it must be retaken. |
| `label` | `likely_anemic` or `likely_not_anemic` (`null` when `ok` is false). |
| `probability_anemic` | Model output after test-time augmentation, 0–1. Not a calibrated risk. |
| `threshold` | Cut-off used for `label`. |
| `confidence` | 0.5–1.0: how far the probability is from the threshold (0.5 = on the threshold, 1.0 = at 0 or 1). A display aid, not a probability of being right. |
| `problems` / `problem_messages` | Quality-check codes (section 2) and their texts in English and Kinyarwanda. |
| `advice` | What the health worker should do, in `en` and `rw`. |
| `note` | Fixed reminder that this is screening, not diagnosis. |
| `model` | Model name from the model card. |
| `elapsed_ms` | Server time for this prediction. Target: under 3000 ms. |

## 4. Privacy

- No name, ID, age or sex is asked for.
- Uploads stay in memory (`MemoryFileUploadHandler`, 10 MB limit); there is no database (`DATABASES = {}`) and no media folder. The photo is gone when the request ends.
- The browser draws the photo on a canvas locally for the crop box; only the file and four numbers are sent.
- Security headers: `X-Content-Type-Options: nosniff`, `Referrer-Policy: same-origin`, `X-Frame-Options: DENY`; with `HEMOSIGHT_DEBUG=0`, a secret key must be set in `HEMOSIGHT_SECRET_KEY`.

## 5. Kinyarwanda texts

All Kinyarwanda strings (advice, note, retake messages, page text) are first drafts. **A native-speaking teammate must check them before any demo with health workers.** They are kept in one place: `ADVICE`, `NOTE` and `PROBLEM_TEXT` in `src/hemosight/inference.py`, and the templates in `app/screening/templates/screening/`.

## 6. Run it

```bash
# once: create the environment (see README) and train the model (notebook 03) so that
# models/model_card.json and models/hemosight_<backbone>.pt exist
cd app
../.venv/Scripts/python manage.py runserver 0.0.0.0:8000
```

Open `http://127.0.0.1:8000/`. To try it on a phone on the same Wi-Fi, start it as above and open `http://<computer's LAN IP>:8000/` after adding that IP to `HEMOSIGHT_ALLOWED_HOSTS` (comma-separated). The camera opens from the file input on Android and iOS.

Tests (they use a stand-in model with random weights, so they run without the trained model):

```bash
cd app
../.venv/Scripts/python manage.py test screening
```

They cover: health check, missing file, a file that is not an image, a ready cut-out, a photo with a box, a dark photo (retake), a tiny box (retake), the pages, and the no-JavaScript fallback. Every test prediction must finish in under 3000 ms.
