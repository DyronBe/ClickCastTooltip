#!/usr/bin/env bash
# Copie l'addon (le .toc et les fichiers qu'il liste) dans les clients WoW _forever_ et _retail_.
# Usage : ./deploy.sh  (WOW_DIR=... pour un autre dossier d'installation)
set -euo pipefail
cd "$(dirname "$0")"
name="$(basename "$PWD")"
WOW="${WOW_DIR:-/mnt/d/BattlenetGames/World of Warcraft}"
mapfile -t files < <(grep -v '^\s*\(#\|$\)' "$name.toc" | tr -d '\r')
for flavor in _forever_ _retail_; do
    dest="$WOW/$flavor/Interface/AddOns/$name"
    mkdir -p "$dest"
    cp "$name.toc" Logo.tga "${files[@]}" "$dest/"
    echo "déployé : $dest"
done
