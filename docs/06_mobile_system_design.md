# 06 — Offline mobile app: system design

HemoSight for phones is a Flutter app for Android. It runs the anemia model, the eyelid cut-out and all record keeping **on the phone, with no internet and no central database** (decisions D18–D20). This document explains how the whole system works, who uses it, which screens and dashboards each person needs, what is stored, and why.

## 1. Context and constraints

| Constraint | Source | Consequence for the design |
| --- | --- | --- |
| Works without internet | Team decision (D18); community health workers (CHWs) work in villages with weak or no network | Model (ONNX, 8.8 MB) and cut-out steps are inside the app. No feature needs a network. The app does not request the INTERNET permission. |
| No central database; data only on the phone's disk | Team decision (D18) | Each phone is self-contained. Supervisors look at the CHW's phone (behind a supervisor PIN) or at an exported report. Totals across phones are made outside the app from exported files. |
| Store no names; delete photos after prediction | Project guide (D19) | Records use an optional child code, age, sex and village. The photo is held in memory, used once and deleted, including the camera's temporary file. No free-text fields (they invite names). |
| Children 6–59 months | Project guide | Age is entered in months, 6 to 59; outside that range the app refuses to screen. |
| Recall ≥ 0.80 for anemic children | Project guide | The threshold chosen on validation data (notebook 03) ships in `model_meta.json` and is never changed in the app. |
| Under 3 s per photo, on CPU | Project guide | Cut-out 7 ms on a laptop; MobileNetV2 with 4-flip TTA in ONNX Runtime about 0.3–1 s on a mid-range Android phone. Runs in a background isolate so the screen never freezes. |
| English and Kinyarwanda | Project guide | Every screen string exists in both; the language can be switched at any time. Kinyarwanda drafts must be checked by a native-speaking teammate. |

## 2. Who uses it and what they need

| Person | Uses the app how | Needs to see | Must not see / do |
| --- | --- | --- | --- |
| **Community health worker (CHW)**, the phone's owner | Daily: screens children at home visits and growth-monitoring days | A fast screening flow; a clear result and what to say; a list of referred children to follow up; own monthly totals | Raw model details by default; anything that looks like a diagnosis |
| **Caregiver (parent)** | Looks at the screen with the CHW; does not operate the app | Plain result in Kinyarwanda, what to do next, a referral slip (code + date) to carry to the health centre | Probabilities without explanation |
| **Health-centre supervisor** (nurse in charge of CHWs) | Monthly visit; opens the supervisor area on the CHW's phone with a separate PIN | Totals, referral and follow-up completion, blood-test confirmations, photo-quality (retake) rate, results by age group, sex and village; export a report | Child-level records beyond the code (there are no names anyway) |
| **Project / data team** (us) | Testing and evaluation | Model version, threshold, validation results, limits; exported anonymised CSV to compare app results with blood tests | — |

## 3. How it works end to end

```
 CHW opens app ─► PIN ─► Home
                          │
                          ├─► New screening
                          │     1. Child: code (optional), age in months, sex, village
                          │     2. Photo guide ─► camera (or gallery)
                          │     3. Draw box around the inner lower eyelid
                          │     4. On-phone analysis (background isolate)
                          │          decode + EXIF rotate ─► crop box ─► shrink to ≤1600 px
                          │          ─► quality checks ─► cut-out (Otsu + palpebral band)
                          │          ─► quality checks ─► 128×384 letter-box ─► ONNX model
                          │     5a. Retake  (too dark / blurry / no eyelid …) ─► back to 2
                          │     5b. Result: "Refer for blood test" or "Likely not anemic"
                          │          photo deleted ─► record saved (no photo, no name)
                          │          referral slip shown to caregiver
                          │
                          ├─► Follow-ups: referred children ─► enter blood-test Hb or "did not go"
                          ├─► History: all screenings, search by child code
                          ├─► Insights: own monthly totals
                          └─► Supervisor (2nd PIN) ─► dashboard ─► export CSV / PDF (share sheet)
```

The pipeline in step 4 is a line-by-line port of the Python reference (`src/hemosight/segment.py`, `preprocess.py`) to Dart (`mobile/lib/core/pipeline/`). The ONNX graph contains normalisation, the CNN, sigmoid and 4-flip test-time augmentation, so the phone only has to deliver the 128 × 384 RGB letter-box (see `scripts/export_onnx.py`, which checks ONNX against PyTorch).

### What the Django app is for now

The Django web app and JSON API (`docs/04_api.md`) remain the reference implementation, the demo the project guide asks for, and the place where the Python pipeline is tested. The phone app does not call it (D18).

## 4. Screens

| # | Screen | Purpose and content |
| --- | --- | --- |
| 1 | Splash | Logo while the database and model load. |
| 2 | Onboarding (4 pages, first launch only) | (a) What HemoSight does: screening, not diagnosis. (b) How to take the photo: daylight, no flash, pull the lower eyelid down, fill the frame. (c) Privacy: no names, photos deleted at once, data never leaves the phone. (d) A blood test always decides; refer when in doubt. |
| 3 | Setup | Language; work area (village/cell, sector); create the 4-digit app PIN; create the supervisor PIN (entered by the supervisor). |
| 4 | Lock | PIN pad on every launch and after 5 minutes in the background. |
| 5 | Home (CHW dashboard) | Hero card with this month's screenings and referrals; big "New screening" button; follow-ups due (with overdue count); last 5 screenings. |
| 6 | New screening: child | Child code (optional), age stepper 6–59 months, sex, village (pre-filled from setup). |
| 7 | New screening: photo guide + capture | Three picture tips, then camera or gallery. |
| 8 | New screening: crop | Photo with a draggable box; hint "only the pink inner eyelid". |
| 9 | Analysing | Progress with the three steps (checking photo, finding eyelid, assessing). |
| 10 | Retake | Which problem, how to fix it, "Take again". Counted as a quality event. |
| 11 | Result | Status card (refer / not refer), confidence bar, advice in the chosen language plus the other language, "screening not diagnosis" note; buttons "Show referral slip" and "Done". |
| 12 | Referral slip | Large child code, date, "Go to the health centre for a blood test (Hb) within 14 days"; shown to the caregiver. |
| 13 | Follow-ups | Referred children: pending, overdue (> 14 days), done. Enter Hb (g/dL) from the blood test, or mark "did not go". |
| 14 | History | All screenings, newest first; search by child code; filter by result. |
| 15 | Insights (CHW) | This month vs last month, referral rate, follow-up completion, by age group and sex. |
| 16 | Supervisor dashboard (PIN) | See section 5. |
| 17 | Settings | Language, change PIN, about the model, export, delete all data. |
| 18 | About | What the model was trained on, measured accuracy (from `model_meta.json`), limits, team, licences. |

## 5. Dashboards and indicators

All indicators are computed on the phone from the local database for a chosen period (this month, last month, last 3 months, all).

### CHW (Home + Insights)

| Indicator | Definition | Why the CHW needs it |
| --- | --- | --- |
| Screened | number of saved screenings | Own activity |
| Referred | screenings with result "refer" | Workload for follow-up |
| Follow-ups due / overdue | referred, no outcome yet; overdue after 14 days | Who to visit again |
| Follow-up completion | referred children with an outcome ÷ referred | Are children reaching the blood test? |

### Supervisor

| Indicator | Definition | Decision it supports |
| --- | --- | --- |
| Screened, referred, referral rate | as above | Activity; a referral rate far from the local anemia prevalence suggests poor photos or a model problem |
| Follow-up completion | referred with Hb entered or "did not go" ÷ referred | Referral pathway working? |
| Blood-test confirmation (PPV) | Hb < 11 g/dL ÷ referred children with an Hb result | How many referrals were truly anemic. Recall cannot be measured in the field because non-referred children are not tested (verification bias); stated on screen. |
| Mean Hb of tested children | from entered results | Severity seen in the area |
| Retake rate | quality events ÷ (quality events + screenings) | Training need for photo technique |
| By age group (6–11, 12–23, 24–59 months), sex, village | counts and referral rate | Equity check asked for in the project guide |
| Trend | screenings and referrals per week | Activity over time |
| Model | model version and threshold in use | Traceability |

Export: CSV (one row per screening, no names, no photos) and a one-page PDF summary, shared through the Android share sheet (Bluetooth, USB, messaging) by the supervisor's own choice. The app itself never sends anything.

## 6. Data stored on the phone

SQLite file in the app's private storage (`hemosight.db`). Android sandboxing keeps other apps out; `android:allowBackup="false"` keeps it out of cloud backups so data stays on the device only.

**screenings**

| Column | Type | Notes |
| --- | --- | --- |
| id | text (UUID) | |
| created_at | integer (ms) | |
| child_code | text, nullable | from the child's health card; optional |
| age_months | integer | 6–59 |
| sex | text | `F` / `M` |
| village | text | from a short list set up once |
| label | text | `likely_anemic` / `likely_not_anemic` |
| probability | real | model output |
| threshold | real | threshold in use |
| model_version | text | from `model_meta.json` |
| retakes | integer | quality failures before this result |
| referral_status | text | `not_needed`, `pending`, `completed`, `not_done` |
| hb_g_dl | real, nullable | blood-test result entered at follow-up |
| outcome_at | integer, nullable | when the follow-up outcome was entered |

**quality_events**: id, created_at, problems (comma-separated codes). No child data.

**Settings** (shared preferences): language, onboarding done, work area. **PINs**: salted SHA-256 hashes only.

What is never stored: names, photos, free text, location coordinates, phone identifiers.

## 7. Security and privacy

- App PIN on launch and after 5 minutes away; supervisor area behind a second PIN; 5 wrong tries lock entry for 30 s.
- No INTERNET permission in the release manifest: the app cannot send data even by mistake.
- Photos: the bytes stay in memory; the image picker's temporary file is deleted right after analysis.
- "Delete all data" in settings wipes the database and settings (confirmed twice).
- Not done (future work): encrypting the database file (SQLCipher). Lower priority because no names are stored.

## 8. Design system

Bank-app standard: strong brand colour, very clean, big numbers, few words. Revised on 2026-12-15 after the team's logo was made (decision D24).

### Logo

The mark is an eye whose iris is a blood drop; the lower lid is a coral curve, a nod to the inner eyelid the app reads. Master files are in `branding/`. `scripts/make_brand_assets.py` builds every file the app uses from them:

| Output | Use |
| --- | --- |
| `mobile/assets/brand/symbol_white.png` | logo on brand-coloured surfaces (splash, headers, PIN screens) |
| `mobile/assets/brand/symbol_color.png`, `wordmark.png` | logo on white (reports, slides) |
| `res/mipmap-*/ic_launcher_{background,foreground,monochrome}.png`, `mipmap-anydpi-v26/ic_launcher.xml` | Android adaptive icon; the symbol sits inside the 66 dp safe circle; monochrome layer for Android 13 themed icons |
| `res/mipmap-*/ic_launcher.png` | legacy rounded-square icon |
| `res/drawable-*/splash_symbol.png` | Android launch screen (all versions, including the Android 12 splash API) |

### Colour tokens

Taken from the logo gradient. Every screen opens with a brand-gradient header with rounded bottom corners; numbers sit in colour-filled tiles.

| Token | Value | Use |
| --- | --- | --- |
| `ink` | #0A1640 | primary text, dark buttons |
| `brand` | #2647FF | primary buttons, active tab, selected chips |
| `brandBright` / `brandDeep` | #5373FF / #0B1D8C | ends of `heroGradient` |
| `brandNight` | #061159 | launch screen, crop screen |
| `accent` | #F84857 | coral from the logo, crop-box corners |
| `violet` | #6E4BFF | extra KPI colour (rates) |
| `bg` / `surface` / `line` | #F2F4FA / #FFFFFF / #E2E7F2 | background, cards, dividers |
| `text2` / `muted` | #545F78 / #8A93A8 | labels, hints |
| `refer` / `referBg` | #D12339 / #FFE9EC | "refer for blood test" |
| `ok` / `okBg` | #0E7C4A / #E2F6EC | "likely not anemic" |
| `warn` / `warnBg` | #A15C00 / #FFF0D9 | retake, overdue |

Gradients: `heroGradient` (brand), `referGradient` (red), `okGradient` (green), `warnGradient` (amber), `violetGradient`. The result screen header turns fully red or green, so the answer is clear from across the room. Status text colours meet 4.5:1 on white and on their soft background; white text sits only on the darker part of each gradient.

### Words

One short line per idea. Explanations that repeated the title were removed (onboarding bodies, setup help, tip sub-lines, empty-state bodies, the English copy of the caregiver message on the result screen). The caregiver message is shown in Kinyarwanda only; the referral slip stays bilingual.

### Motion

Tokens `M.fast` 180 ms, `M.med` 320 ms, `M.slow` 560 ms, curve `M.emphasized` (0.2, 0, 0, 1).

- Opening: the Android launch screen (night blue + white eye) hands over to a Flutter animation in which a brand gradient grows out of the logo to fill the screen, a light ring runs ahead of it, the logo lifts and the name fades in (1.8 s), then cross-fades into the first screen.
- Page changes: new pages slide in 12% from the right while fading in; the page underneath drifts left and dims (`FadeSlidePageTransitionsBuilder`).
- Tabs cross-fade; root changes (onboarding → setup → lock → home) fade and lift.
- Content cards rise into place one after another (`Reveal`); headline numbers count up (`CountUp`); bars grow; the result icon pops in.
- Onboarding: the header gradient blends to each page's colour; the illustration chips float.

Type: Manrope (bundled, works offline). Spacing 4–8–12–16–20–24–32. Radius 16 (controls), 22 (cards), 30 (hero/header). Touch targets ≥ 48 dp. Status is never shown by colour alone: every status has an icon and a word.

## 9. Testing plan

| Test | How |
| --- | --- |
| Pipeline parity Dart vs Python | Same crops through both; masks and probabilities compared (`mobile/test/`, fixtures generated by `scripts/make_mobile_fixtures.py`, kept out of git because of the dataset licence). |
| Unit tests | Otsu, morphology, connected components, palpebral band, letter-box, quality checks, indicator maths. |
| Speed | Time per photo on a real Android phone (target < 3 s). |
| Usability | A teammate who has never seen the app screens 5 "children" (photos) with the Kinyarwanda interface. |
| Offline | Phone in airplane mode for the whole session. |

## 10. Known limits

- Accuracy is that of the model, which did **not** meet the project targets on the test set (recall 0.64, AUROC 0.61; `docs/03_model_report.md`). The app is a working demonstration of the full offline system, not a validated screening tool.
- The cut-out on ordinary phone photos is the weakest link (median IoU 0.51 with hand masks; AUROC 0.82 → 0.65 on Eyes-defy; `docs/04_api.md`).
- Field accuracy shown to supervisors is PPV only; recall needs blood tests for non-referred children too.
- One phone = one CHW. Sharing a phone between CHWs is not supported.
- Totals across phones need exported files combined by hand.
