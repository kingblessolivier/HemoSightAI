import hashlib
import io
import os
import sys
import tempfile
import urllib.request
import zipfile
from pathlib import Path

import numpy as np
import streamlit as st
from PIL import Image, ImageOps
from streamlit_cropper import st_cropper

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "src"))
from hemosight.inference import Predictor  # noqa: E402

T = {
    "en": dict(title="Anemia screening", tagline="Photo of the inner lower eyelid. For children 6–59 months.",
               child="Child", age="Age (months)", sex="Sex", girl="Girl", boy="Boy", photo="Photo",
               take="Take a photo", upload="Upload a photo",
               how="Pull the lower eyelid down gently, in daylight, no flash. Hold the phone still.",
               box="Drag the box so it covers the pink inner eyelid only.", check="Check",
               auto="The app finds the inner eyelid by itself.", draw="Draw the box myself",
               refer="Likely anemic", ok="Likely not anemic", retake="Please take the photo again",
               score="Model score", cut_at="refer at", found="Eyelid the model looked at",
               privacy="Photos are used once for this check and never saved.",
               no_model="The model is not available yet. Try again later.", lang="Language"),
    "rw": dict(title="Gusuzuma amaraso make", tagline="Ifoto y'imbere y'igihenehene cyo hasi. Ku bana b'amezi 6–59.",
               child="Umwana", age="Imyaka (mu mezi)", sex="Igitsina", girl="Umukobwa", boy="Umuhungu", photo="Ifoto",
               take="Fata ifoto", upload="Shyiraho ifoto",
               how="Manura buhoro igihenehene cyo hasi, ku manywa, nta flash. Fata telefone neza utanyeganyega.",
               box="Kurura agasanduku gapfuke igice cy'iroza cy'imbere gusa.", check="Suzuma",
               auto="Porogaramu ishaka ubwayo igice cy'imbere cy'igihenehene.", draw="Nzishushanyiriza agasanduku",
               refer="Birashoboka ko afite amaraso make", ok="Birashoboka ko nta maraso make afite",
               retake="Ongera ufotore", score="Amanota y'icyitegererezo", cut_at="kohereza guhera kuri",
               found="Igihenehene cyasuzumwe", privacy="Amafoto akoreshwa rimwe gusa kandi ntabikwa.",
               no_model="Icyitegererezo ntikiraboneka. Ongera ugerageze nyuma.", lang="Ururimi"),
}
BRAND, REFER, OK = "#0D2785", "#C62839", "#0E7C4A"

st.set_page_config(page_title="HemoSight AI", page_icon=str(ROOT / "branding" / "hemosight_app_icon.png"), layout="centered")
st.markdown("""<style>
.block-container {max-width: 720px; padding-top: 2rem;}
.card {border: 1px solid #E3E7EF; border-radius: 16px; padding: 1.2rem 1.4rem; background: #fff; margin: .6rem 0;}
.result {border-radius: 16px; padding: 1.2rem 1.4rem; margin: .8rem 0; color: #fff;}
.result h3 {color: #fff; margin: 0 0 .3rem 0;}
.muted {color: #5B6478; font-size: .9rem;}
</style>""", unsafe_allow_html=True)


def _setting(key):
    try:
        return st.secrets.get(key) or os.environ.get(key)
    except Exception:
        return os.environ.get(key)


def _fetch_model(url: str, sha256: str, dest: Path):
    if (dest / "hemosight.onnx").exists():
        return
    data = urllib.request.urlopen(url, timeout=120).read()
    if hashlib.sha256(data).hexdigest() != sha256:
        raise RuntimeError("model download does not match its checksum")
    zipfile.ZipFile(io.BytesIO(data)).extractall(dest)


@st.cache_resource(show_spinner=False)
def load_predictor():
    models = Path(_setting("HEMOSIGHT_MODELS_DIR") or ROOT / "models")
    url, sha = _setting("HEMOSIGHT_MODEL_URL"), _setting("HEMOSIGHT_MODEL_SHA256")
    if url and sha:
        models = Path(tempfile.gettempdir()) / f"hemosight_model_{sha[:12]}"
        _fetch_model(url, sha, models)
    return Predictor(models)


lang = st.sidebar.radio("Language / Ururimi", ["en", "rw"], format_func=lambda k: {"en": "English", "rw": "Kinyarwanda"}[k])
t = T[lang]
st.image(str(ROOT / "branding" / "hemosight_logo_wordmark.png"), width=220)
st.markdown(f"## {t['title']}")
st.markdown(f"<p class='muted'>{t['tagline']}</p>", unsafe_allow_html=True)

try:
    predictor = load_predictor()
except Exception:
    st.error(t["no_model"])
    st.stop()

st.markdown(f"#### {t['child']}")
c1, c2 = st.columns(2)
age = c1.number_input(t["age"], min_value=6, max_value=60, value=24, step=1)
sex = c2.radio(t["sex"], ["Female", "Male"], format_func=lambda s: t["girl"] if s == "Female" else t["boy"], horizontal=True)

st.markdown(f"#### {t['photo']}")
st.caption(t["how"])
tab_cam, tab_up = st.tabs([t["take"], t["upload"]])
shot = tab_cam.camera_input(t["take"], label_visibility="collapsed")
upload = tab_up.file_uploader(t["upload"], type=["jpg", "jpeg", "png", "heic", "webp"], label_visibility="collapsed")
src = upload or shot
if src is None:
    st.caption(t["privacy"])
    st.stop()

img = ImageOps.exif_transpose(Image.open(src))
is_cutout = img.mode in ("RGBA", "LA") and (np.asarray(img.convert("RGBA"))[..., 3] < 255).mean() > 0.05
box = None
if is_cutout:
    crop = img.convert("RGBA")
    st.image(crop, width=320)
else:
    crop = img.convert("RGB")
    crop.thumbnail((1600, 1600))
    if st.toggle(t["draw"], key="draw"):
        st.caption(t["box"])
        crop = st_cropper(crop, realtime_update=True, box_color=BRAND, aspect_ratio=None, return_type="image", key="crop")
        box = (0, 0, crop.width, crop.height)
    else:
        st.image(crop, width=320)
        st.caption(t["auto"])

if st.button(t["check"], type="primary", use_container_width=True):
    buf = io.BytesIO()
    crop.save(buf, format="PNG")
    with st.spinner(""):
        r = predictor.predict(buf.getvalue(), box=box, age_months=age, sex=sex)
    del buf
    if not r["ok"]:
        msgs = "".join(f"<li>{m[lang]}</li>" for m in r["problem_messages"])
        st.markdown(f"<div class='card'><b>{t['retake']}</b><ul>{msgs}</ul></div>", unsafe_allow_html=True)
    else:
        refer = r["label"] == "likely_anemic"
        st.markdown(f"<div class='result' style='background:{REFER if refer else OK}'><h3>{t['refer'] if refer else t['ok']}</h3>"
                    f"{r['advice'][lang]}</div>", unsafe_allow_html=True)
        c1, c2 = st.columns([1, 1])
        c1.metric(t["score"], f"{r['probability_anemic']:.0%}", help=f"{t['cut_at']} {r['threshold']:.0%}")
        c2.image(r["cutout"], caption=t["found"], use_container_width=True)
        st.caption(r["note"][lang])
st.caption(t["privacy"])
