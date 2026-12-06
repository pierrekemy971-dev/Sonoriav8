#!/usr/bin/env python3
"""Ajuste le projet Android genere par `flutter create` :
- minSdk 24 (requis par Firebase)
- active Google Services si google-services.json est present
"""
import re
import shutil
from pathlib import Path

root = Path(__file__).resolve().parent.parent
android = root / "android"


def find(*names):
    for n in names:
        p = android / n
        if p.exists():
            return p
    return None


app_gradle = find("app/build.gradle.kts", "app/build.gradle")
settings_gradle = find("settings.gradle.kts", "settings.gradle")
assert app_gradle, "build.gradle de l'appli introuvable"

# --- minSdk ---
txt = app_gradle.read_text()
txt = re.sub(r"minSdk\s*=\s*flutter\.minSdkVersion", "minSdk = 24", txt)
txt = re.sub(r"minSdkVersion\s+flutter\.minSdkVersion", "minSdkVersion 24", txt)
txt = re.sub(r"minSdkVersion\s*=\s*flutter\.minSdkVersion", "minSdkVersion = 24", txt)
app_gradle.write_text(txt)

# --- Google Services (optionnel) ---
gs = root / "google-services.json"
if gs.exists() and settings_gradle:
    shutil.copy(gs, android / "app" / "google-services.json")
    kts = settings_gradle.suffix == ".kts"

    s = settings_gradle.read_text()
    if "com.google.gms.google-services" not in s:
        line = (
            'id("com.google.gms.google-services") version "4.4.2" apply false'
            if kts
            else 'id "com.google.gms.google-services" version "4.4.2" apply false'
        )
        s = re.sub(
            r"(\n[ \t]*)(id\s*\(?\s*\"com\.android\.application\"[^\n]*)",
            lambda m: f"{m.group(1)}{m.group(2)}{m.group(1)}{line}",
            s,
            count=1,
        )
        settings_gradle.write_text(s)

    a = app_gradle.read_text()
    if "com.google.gms.google-services" not in a:
        plug = (
            'id("com.google.gms.google-services")'
            if app_gradle.suffix == ".kts"
            else 'id "com.google.gms.google-services"'
        )
        a = re.sub(
            r"(\n[ \t]*)(id\s*\(?\s*\"com\.android\.application\"\)?)",
            lambda m: f"{m.group(1)}{m.group(2)}{m.group(1)}{plug}",
            a,
            count=1,
        )
        app_gradle.write_text(a)
    print("Google Services active")
else:
    print("Pas de google-services.json : comptes et playlists partagees desactives dans cet APK")
