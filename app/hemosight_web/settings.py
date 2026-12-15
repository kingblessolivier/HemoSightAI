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
ALLOWED_HOSTS = os.environ.get("HEMOSIGHT_ALLOWED_HOSTS", "localhost,127.0.0.1").split(",")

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

SECURE_CONTENT_TYPE_NOSNIFF = True
X_FRAME_OPTIONS = "DENY"
SECURE_REFERRER_POLICY = "same-origin"
