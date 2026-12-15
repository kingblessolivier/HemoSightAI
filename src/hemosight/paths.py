"""Project paths. Every notebook and script imports these so folders are defined once."""
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]

DATA_RAW = ROOT / "data" / "raw"
DATA_PROCESSED = ROOT / "data" / "processed"

GHANA_RAW = DATA_RAW / "ghana_conjunctiva_nt7r8hv2pz"
EYES_DEFY_RAW = DATA_RAW / "eyes_defy_anemia" / "dataset_anemia"
ROBOFLOW_RAW = DATA_RAW / "roboflow_anemia_v1"  # not used for training, see decision D3

MODELS = ROOT / "models"
REPORTS = ROOT / "reports"
FIGURES = REPORTS / "figures"

for _p in (DATA_PROCESSED, MODELS, FIGURES):
    _p.mkdir(parents=True, exist_ok=True)
