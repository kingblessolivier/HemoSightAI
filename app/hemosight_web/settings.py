"""Django settings for the HemoSight demo app.

Privacy by design (project guide, "Risks and ethics"):
- No database, no user accounts, no sessions: nothing about a child is stored.
- Uploads are kept in memory only (MemoryFileUploadHandler) and dropped after the
  prediction; no file is ever written to disk.
"""
import os
import sys
from pathlib import Path

BASE_DIR = Path(__file__).resolve().parent.parent          # app/
PROJECT_ROOT = BASE_DIR.parent                             # repository root
sys.path.insert(0, str(PROJECT_ROOT / "src"))              # make `hemosight` importable

DEBUG = os.environ.get("HEMOSIGHT_DEBUG", "1") == "1"
SECRET_KEY = os.environ.get("HEMOSIGHT_SECRET_KEY", "dev-only-key-change-me" if DEBUG else "")
if not SECRET_KEY:
    raise RuntimeError("Set HEMOSIGHT_SECRET_KEY when HEMOSIGHT_DEBUG=0")
ALLOWED_HOSTS = [h for h in os.environ.get("HEMOSIGHT_ALLOWED_HOSTS", "localhost,127.0.0.1").split(",") if h]
# Render sets RENDER_EXTERNAL_HOSTNAME (e.g. hemosight.onrender.com) on its servers.
if os.environ.get("RENDER_EXTERNAL_HOSTNAME"):
    ALLOWED_HOSTS.append(os.environ["RENDER_EXTERNAL_HOSTNAME"])
CSRF_TRUSTED_ORIGINS = [f"https://{h}" for h in ALLOWED_HOSTS if h not in ("localhost", "127.0.0.1")]

INSTALLED_APPS = [
    "django.contrib.staticfiles",
    "screening",
]
MIDDLEWARE = [
    "django.middleware.security.SecurityMiddleware",
    "django.middleware.common.CommonMiddleware",
    "django.middleware.csrf.CsrfViewMiddleware",
    "django.middleware.clickjacking.XFrameOptionsMiddleware",
]
ROOT_URLCONF = "hemosight_web.urls"
TEMPLATES = [{
    "BACKEND": "django.template.backends.django.DjangoTemplates",
    "DIRS": [],
    "APP_DIRS": True,
    "OPTIONS": {"context_processors": ["django.template.context_processors.request"]},
}]
WSGI_APPLICATION = "hemosight_web.wsgi.application"

DATABASES = {}  # nothing is stored

# Uploads: memory only, 10 MB limit
FILE_UPLOAD_HANDLERS = ["django.core.files.uploadhandler.MemoryFileUploadHandler"]
MAX_UPLOAD_BYTES = 10 * 1024 * 1024
FILE_UPLOAD_MAX_MEMORY_SIZE = MAX_UPLOAD_BYTES
DATA_UPLOAD_MAX_MEMORY_SIZE = MAX_UPLOAD_BYTES + 1024 * 1024

LANGUAGE_CODE = "en"
USE_I18N = False
USE_TZ = True
STATIC_URL = "static/"
STATIC_ROOT = BASE_DIR / "staticfiles"
STORAGES = {"default": {"BACKEND": "django.core.files.storage.FileSystemStorage"},
            "staticfiles": {"BACKEND": "whitenoise.storage.CompressedManifestStaticFilesStorage"
                            if not DEBUG else "django.contrib.staticfiles.storage.StaticFilesStorage"}}

SECURE_CONTENT_TYPE_NOSNIFF = True
X_FRAME_OPTIONS = "DENY"
SECURE_REFERRER_POLICY = "same-origin"

if not DEBUG:
    MIDDLEWARE.insert(1, "whitenoise.middleware.WhiteNoiseMiddleware")  # serves /static/ under gunicorn
    # Hosted behind Render's HTTPS proxy (decision D30)
    SECURE_PROXY_SSL_HEADER = ("HTTP_X_FORWARDED_PROTO", "https")
    SECURE_SSL_REDIRECT = True
    CSRF_COOKIE_SECURE = True
    SESSION_COOKIE_SECURE = True
    SECURE_HSTS_SECONDS = 60 * 60 * 24
