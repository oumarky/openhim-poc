#!/usr/bin/env bash
# =============================================================================
# OpenHIM POC - Arrêt de la stack (sans supprimer les volumes)
# Usage: ./scripts/stop.sh [profil...]
# =============================================================================

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(dirname "$SCRIPT_DIR")"
cd "$PROJECT_ROOT"

GREEN='\033[0;32m'
BLUE='\033[0;34m'
NC='\033[0m'

echo -e "${BLUE}=== OpenHIM POC - Arrêt ===${NC}"

COMPOSE_CMD="docker compose"
if [[ $# -gt 0 ]]; then
    PROFILE_ARGS=""
    for profile in "$@"; do
        PROFILE_ARGS="$PROFILE_ARGS --profile $profile"
    done
    COMPOSE_CMD="$COMPOSE_CMD $PROFILE_ARGS"
fi

echo "Commande: $COMPOSE_CMD stop"
eval "$COMPOSE_CMD stop"

echo -e "${GREEN}✅ Stack arrêtée (volumes conservés)${NC}"
echo "Pour redémarrer: ./scripts/start.sh ${*:-}"