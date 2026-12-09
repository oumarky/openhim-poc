#!/usr/bin/env bash
# =============================================================================
# OpenHIM POC - Arrêt de la stack SANS supprimer ni conteneurs ni volumes
# Usage : ./scripts/stop.sh [core|hapi|dhis2|openmrs ...]   (sans profil : tout)
# Idempotent. Les données (volumes) sont conservées ; redémarrer avec start.sh.
# =============================================================================
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

require_docker
build_flags "$@"
info "=== OpenHIM POC - Arrêt (${*:-tous les profils}) ==="
docker compose $PFLAGS stop
ok "Stack arrêtée (volumes conservés). Redémarrage : ./scripts/start.sh ${*:-}"
