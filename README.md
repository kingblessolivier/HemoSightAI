# HemoSight AI

A web tool and an offline Android app that look at a photo of a child's inner lower eyelid (conjunctiva) and says whether the child is **likely anemic** and should be sent for a blood test. It is a screening aid for community health workers. It does not diagnose: only a blood test confirms anemia.

Team project for the Advanced Applied AI course, PACE Institute: NSENGIMANA Olivier, NIYONTEZE Alphonse, MUNEZERO Michel, NSHIMIYIMANA Thacien.

## Where things are

| Path | What it holds |
| --- | --- |
| `data/raw/` | Downloaded datasets, never edited and never committed (see `.gitignore`). |
| `data/processed/` | Cleaned tables and the fixed train/validation/test split (CSV). |
| `src/hemosight/` | Shared Python code used by notebooks and the app. |
| `notebooks/` | One repeatable notebook per stage, numbered in the order they run. |
| `models/` | Trained model weights and their settings (weights are not committed). |
| `reports/figures/` | Plots produced by the notebooks. |
| `app/` | Django web app and prediction API. |
| `mobile/` | Offline Flutter app for health workers (model runs on the phone). |
| `branding/` | Master logo files; `scripts/make_brand_assets.py` builds the app icon, splash and in-app logos from them. |
| `scripts/` | Stand-alone tools: segmentation check, ONNX export, mobile parity check, brand assets, Rwanda location list. |
| `docs/` | Written documentation of every stage, plus the decisions log. |

## Documentation

0. [docs/00_project_walkthrough.md](docs/00_project_walkthrough.md): the whole project in one document, from dataset download to API and phone app (for explaining it to the team).
1. [docs/decisions_log.md](docs/decisions_log.md): every decision, with date, reason and alternatives.
2. [docs/01_data_quality_log.md](docs/01_data_quality_log.md): what we checked in the data, what we found, what we changed.
3. [docs/02_baseline_report.md](docs/02_baseline_report.md): naive and colour baselines and the first CNN.
4. [docs/03_model_report.md](docs/03_model_report.md): model choice, training, threshold, final test results.
5. [docs/04_api.md](docs/04_api.md): the prediction API and the web app, quality checks, segmentation accuracy, privacy, how to run.
6. `docs/05_test_report.md`: tests with new photos and in different light.
7. [docs/06_mobile_system_design.md](docs/06_mobile_system_design.md): the offline app: users, screens, dashboards, data, security, design system.

## Setup (Windows, CPU only)

```bash
python -m venv .venv
.venv/Scripts/python -m pip install torch torchvision --index-url https://download.pytorch.org/whl/cpu
.venv/Scripts/python -m pip install -r requirements.txt
```

## Data

The datasets are not in this repository. Download them into `data/raw/` with these folder names:

| Folder | Source | Licence |
| --- | --- | --- |
| `data/raw/ghana_conjunctiva_nt7r8hv2pz/` | Appiahene, Asare, Donkoh (2022), *Application of Machine Learning in Detecting Iron Deficiency Anemia Using Conjunctiva image Dataset from Ghana*, Mendeley Data v1, doi:10.17632/nt7r8hv2pz.1 | CC BY 4.0 |
| `data/raw/eyes_defy_anemia/` | Dimauro et al. (2022), *Eyes-defy-anemia*, IEEE DataPort, doi:10.21227/t5s2-4j73 (Kaggle mirror `harshwardhanfartale/eyes-defy-anemia`, version 1) | CC BY 4.0 |

Then run the notebooks in order, starting with `notebooks/01_data_cleaning_and_split.ipynb`.

## Mobile app (Android)

```bash
.venv/Scripts/python scripts/export_onnx.py          # model -> mobile/assets/model/
.venv/Scripts/python scripts/make_brand_assets.py    # only after changing branding/
.venv/Scripts/python scripts/make_rwanda_locations.py <dir with locations.json and LICENSE>  # only to refresh the location list
cd mobile
flutter test
flutter build apk --release --split-per-abi
```

Install `mobile/build/app/outputs/flutter-apk/app-arm64-v8a-release.apk` on most phones (`app-armeabi-v7a-release.apk` on older 32-bit phones).

Rwanda's administrative locations in the app come from [jnkindi/rwanda-locations-json](https://github.com/jnkindi/rwanda-locations-json) (MIT); the licence is kept in `mobile/assets/geo/`.
