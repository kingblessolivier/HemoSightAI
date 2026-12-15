"""Views: upload page, HTML result (no-JavaScript fallback), about page, JSON API.

Privacy: the uploaded file is read into memory, passed to the model and dropped. Nothing
is written to disk or logged, and no name or ID is asked for.
"""
import json

from django.conf import settings
from django.http import JsonResponse
from django.shortcuts import render
from django.views.decorators.csrf import csrf_exempt
from django.views.decorators.http import require_GET, require_POST

from .predictor import get_predictor


def _read_request(request):
    """Return (image bytes or None, box or None, error code or None)."""
    f = request.FILES.get("photo")
    if f is None:
        # Missing, or larger than MAX_UPLOAD_BYTES (the memory-only upload handler drops it)
        return None, None, "missing_or_too_large"
    if f.size > settings.MAX_UPLOAD_BYTES:
        return None, None, "missing_or_too_large"
    raw = f.read()
    box = None
    try:
        vals = [float(request.POST[k]) for k in ("crop_x", "crop_y", "crop_w", "crop_h")]
        if vals[2] > 0 and vals[3] > 0:
            box = tuple(vals)
    except (KeyError, ValueError):
        box = None
    return raw, box, None


@require_GET
def index(request):
    return render(request, "screening/index.html")


@require_POST
def check(request):
    raw, box, err = _read_request(request)
    if err:
        return render(request, "screening/index.html", {"error": "Choose a photo smaller than 10 MB."}, status=400)
    result = get_predictor().predict_bytes(raw, box).to_dict()
    del raw
    return render(request, "screening/result.html", {"r": result})


@require_GET
def about(request):
    p = get_predictor()
    metrics = None
    final = settings.PROJECT_ROOT / "reports" / "04_final_metrics.json"
    if final.exists():
        metrics = json.loads(final.read_text())
    return render(request, "screening/about.html", {"card": p.card, "metrics": metrics})


@csrf_exempt  # stateless JSON API: no cookies or sessions, so CSRF does not apply
@require_POST
def api_predict(request):
    """POST multipart/form-data: photo=<image file>, optional crop_x, crop_y, crop_w, crop_h (image pixels).

    Returns JSON; see docs/04_api.md.
    """
    raw, box, err = _read_request(request)
    if err:
        return JsonResponse({"ok": False, "error": err, "detail": "Send one image in field 'photo', at most 10 MB."}, status=400)
    result = get_predictor().predict_bytes(raw, box).to_dict()
    del raw
    return JsonResponse(result, status=200, json_dumps_params={"ensure_ascii": False})


@require_GET
def api_health(request):
    p = get_predictor()
    return JsonResponse({"status": "ok", "model": p.name, "threshold": p.threshold})
