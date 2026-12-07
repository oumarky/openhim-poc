#!/usr/bin/env bash
# =============================================================================
# OpenHIM POC - Démarrage de la stack
# Usage: ./scripts/start.sh [profil...]
# Exemples: ./scripts/start.sh
#           ./scripts/start.sh hapi
#           ./scripts/start.sh hapi dhis2 openmrs
# =============================================================================

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(dirname "$SCRIPT_DIR")"
cd "$PROJECT_ROOT"

# Couleurs
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

echo -e "${BLUE}=== OpenHIM POC - Démarrage ===${NC}"
echo "Projet: $PROJECT_ROOT"
echo "Profils demandés: ${*:-<aucun> (core seulement)}"
echo ""

# Vérifier .env
if [[ ! -f .env ]]; then
    echo -e "${YELLOW}⚠️  Fichier .env manquant. Copie depuis .env.example...${NC}"
    cp .env.example .env
    chmod 600 .env
    echo "Édite .env avec tes secrets puis relance."
    exit 1
fi

# Charger les variables
set -a
source .env
set +a

# Construire la commande compose avec profils
COMPOSE_CMD="docker compose"
if [[ $# -gt 0 ]]; then
    PROFILE_ARGS=""
    for profile in "$@"; do
        PROFILE_ARGS="$PROFILE_ARGS --profile $profile"
    done
    COMPOSE_CMD="$COMPOSE_CMD $PROFILE_ARGS"
fi

echo "Commande: $COMPOSE_CMD up -d"
eval "$COMPOSE_CMD up -d"

echo ""
echo -e "${BLUE}Attente des healthchecks...${NC}"
# Attendre que les services avec healthcheck soient "healthy"
eval "$COMPOSE_CMD ps --format 'table {{.Name}}\t{{.Status}}'"

echo ""
echo -e "${GREEN}✅ Stack démarrée${NC}"
echo ""
echo "URLs d'accès (sur 127.0.0.1) :"
echo "  OpenHIM Console:      http://localhost:${OPENHIM_CONSOLE_PORT:-9000}"
echo "  OpenHIM Core API:     https://localhost:${OPENHIM_CORE_API_PORT:-8080}/heartbeat"
echo "  Canal HTTP:           http://localhost:${OPENHIM_CHANNEL_HTTP_PORT:-15000}"
echo "  Canal HTTPS:          https://localhost:${OPENHIM_CHANNEL_HTTPS_PORT:-5001}"
[[ -n "${HAPI_FHIR_PORT:-}" ]] && echo "  HAPI FHIR:            http://localhost:${HAPI_FHIR_PORT}/fhir"
[[ -n "${DHIS2_PORT:-}" ]] && echo "  DHIS2:                http://localhost:${DHIS2_PORT}"
[[ -n "${OPENMRS_PORT:-}" ]] && echo "  OpenMRS O3:           http://localhost:${OPENMRS_PORT}"
echo ""
echo "Prochaine étape: ./scripts/validate.sh"