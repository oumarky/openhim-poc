#!/usr/bin/env bash
# =============================================================================
# OpenHIM POC - Écrit versions.lock : digest de chaque image réellement utilisée.
# Usage : ./scripts/lock-versions.sh
# Sources : `docker compose --profile '*' config --images` (liste) et
#           `docker images --digests` (digest local) ; `docker manifest inspect` (arm64 ?).
# N'utilise PAS « docker inspect » sur un conteneur. Aucun secret manipulé.
# Les installations suivantes partent de ce fichier au lieu de redécouvrir les versions.
# =============================================================================
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

require_docker
load_env
OUT="$ROOT_DIR/versions.lock"
TMP="$(mktemp)"; trap 'rm -f "$TMP"' EXIT

{
  echo "# versions.lock - images réellement utilisées, verrouillées par digest"
  echo "# Généré le $(date -u +%Y-%m-%dT%H:%M:%SZ) par scripts/lock-versions.sh"
  echo "# Hôte : $(uname -m) (Apple Silicon = linux/arm64) ; Docker $(docker --version | sed -E 's/Docker version ([^,]*).*/\1/') ; Compose $(docker compose version --short)"
  echo "# Format : <dépôt>@<digest>   # <tag> ; architecture"
  echo "# Utilisation : remplacer l'image du compose par <dépôt>@<digest> pour une réinstallation identique."
  docker compose --profile '*' config --images | sort -u | while read -r img; do
    dg="$(docker images --digests --format '{{.Repository}}:{{.Tag}} {{.Digest}}' | awk -v i="$img" '$1==i{print $2; exit}')"
    if [[ -z "$dg" || "$dg" == "<none>" ]]; then echo "# $img : digest local introuvable (image non téléchargée ?)"; continue; fi
    n="$(docker manifest inspect "$img" 2>/dev/null | grep -c '"architecture": "arm64"' || true)"
    if [[ "${n:-0}" -ge 1 ]]; then arch="arm64 natif"; else arch="PAS de manifeste arm64 : exécuté en émulation amd64"; fi
    echo "${img%:*}@${dg}   # ${img##*:} ; ${arch}"
  done
} > "$TMP"
mv "$TMP" "$OUT"; trap - EXIT
ok "versions.lock écrit ($(grep -vc '^#' "$OUT") images)"
