#!/usr/bin/env bash
# Prepare le projet Android (a lancer une fois, ou par la CI avant la compilation)
set -euo pipefail
cd "$(dirname "$0")/.."

if [ ! -d android ]; then
  flutter create --org com.sonoria --project-name sonoria --platforms android .
fi

# Nos fichiers Android (manifest, MainActivity avec le lecteur de fichiers)
cp -r android_overlay/. android/

python3 tool/patch_gradle.py

# le test genere par defaut ne correspond pas a l'appli
rm -rf test
