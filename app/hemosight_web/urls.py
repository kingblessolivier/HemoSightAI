from django.urls import path

from screening import views

urlpatterns = [
    path("", views.index, name="index"),
    path("check", views.check, name="check"),             # HTML form fallback (works without JavaScript)
    path("about", views.about, name="about"),
    path("api/predict", views.api_predict, name="api_predict"),
    path("api/health", views.api_health, name="api_health"),
]
