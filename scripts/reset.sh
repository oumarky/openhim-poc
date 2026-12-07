#!/usr/bin/env bash
# =============================================================================
# OpenHIM POC - Reset complet (suppression des volumes)
# ATTENTION : IRRÉVERSIBLE - Perte de toutes les données MongoDB
# Usage: ./scripts/reset.sh
# Nécessite confirmation interactive : tapez "RESET"
# =============================================================================

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(dirname "$SCRIPT_DIR")"
cd "$PROJECT_ROOT"

RED='\033[0;31m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

echo -e "${RED}╔═══════════════════════════════════════════════════════════════════════╗${NC}"
echo -e "${RED}║  ⚠️  RESET COMPLET - SUPPRESSION DE TOUS LES VOLUMES DOCKER         ║${NC}"
echo -e "${RED}║                                                                    ║${NC}"
echo -e "${RED}║  Cela va DÉTRUIRE :                                                ║${NC}"
echo -e "${RED}║    - Tous les conteneurs du projet                                 ║${NC}"
echo -e "${RED}║    - Le volume MongoDB (toutes les données, config, utilisateurs)  ║${NC}"
echo -e "${RED}║    - Les volumes des autres services (DHIS2, OpenMRS, etc.)        ║${NC}"
echo -e "${RED}║                                                                    ║${NC}"
echo -e "${RED}║  Cette action est IRRÉVERSIBLE.                                    ║${NC}"
echo -e "${RED}╚═══════════════════════════════════════════════════════════════════════╝${NC}"
echo ""

read -p "Pour confirmer, tapez exactement : RESET  " CONFIRM

if [[ "$CONFIRM" != "RESET" ]]; then
    echo -e "${YELLOW}Annulé - confirmation incorrecte.${NC}"
    exit 1
fi

echo ""
echo -e "${BLUE}=== Arrêt et suppression des conteneurs ===${NC}"
docker compose down --remove-orphans

echo -e "${BLUE}=== Suppression des volumes ===${NC}"
docker volume ls --filter "label=com.docker.compose.project=openhim-poc" -q | xargs -r docker volume rm -f

echo -e "${BLUE}=== Nettoyage des réseaux orphelins ===${NC}"
docker network prune -f --filter "label=com.docker.compose.project=openhim-poc" 2>/dev/null || true

echo ""
echo -e "${GREEN}✅ Reset terminé${NC}"
echo "Pour réinstaller depuis zéro :"
echo "  1. Vérifie/édite .env (secrets déjà générés)"
echo "  2. ./scripts/start.sh"
echo "  3. Reconfigure OpenHIM (clients, canaux) ou restaure une sauvegarde"