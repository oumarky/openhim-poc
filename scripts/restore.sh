#!/usr/bin/env bash
# =============================================================================
# OpenHIM POC - Restauration MongoDB (mongorestore)
# Usage: ./scripts/restore.sh <backup_openhim.gz> <backup_openhim_atna.gz>
# Exemple: ./scripts/restore.sh backups/mongodb-20240115T103000Z.openhim.gz backups/mongodb-20240115T103000Z.atna.gz
# =============================================================================

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(dirname "$SCRIPT_DIR")"
cd "$PROJECT_ROOT"

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

if [[ $# -ne 2 ]]; then
    echo "Usage: $0 <backup_openhim.gz> <backup_openhim_atna.gz>"
    echo "Exemple: $0 backups/mongodb-20240115T103000Z.openhim.gz backups/mongodb-20240115T103000Z.atna.gz"
    exit 1
fi

BACKUP_OPENHIM="$1"
BACKUP_ATNA="$2"

if [[ ! -f "$BACKUP_OPENHIM" ]] || [[ ! -f "$BACKUP_ATNA" ]]; then
    echo -e "${RED}❌ Fichiers de sauvegarde introuvables${NC}"
    exit 1
fi

# Charger .env
if [[ ! -f .env ]]; then
    echo -e "${YELLOW}⚠️  .env manquant${NC}"
    exit 1
fi
set -a
source .env
set +a

echo -e "${YELLOW}⚠️  ATTENTION : Cette opération ÉCRASE les bases openhim et openhim_atna actuelles.${NC}"
echo "Fichiers :"
echo "  $BACKUP_OPENHIM"
echo "  $BACKUP_ATNA"
echo ""
read -p "Tapez 'RESTORE' pour confirmer : " CONFIRM
if [[ "$CONFIRM" != "RESTORE" ]]; then
    echo "Annulé."
    exit 1
fi

echo -e "${BLUE}=== Restauration MongoDB ===${NC}"

# Vérifier que MongoDB tourne
if ! docker compose ps mongodb --format '{{.Status}}' | grep -q 'running'; then
    echo "Démarrage de MongoDB..."
    docker compose start mongodb
    sleep 5
fi

echo "Restauration de 'openhim'..."
docker compose exec -T mongodb mongorestore \
    -u admin -p "$MONGO_INITDB_ROOT_PASSWORD" \
    --authenticationDatabase admin \
    --db openhim \
    --drop \
    --gzip \
    --archive < "$BACKUP_OPENHIM"

echo "Restauration de 'openhim_atna'..."
docker compose exec -T mongodb mongorestore \
    -u admin -p "$MONGO_INITDB_ROOT_PASSWORD" \
    --authenticationDatabase admin \
    --db openhim_atna \
    --drop \
    --gzip \
    --archive < "$BACKUP_ATNA"

echo -e "${GREEN}✅ Restauration terminée${NC}"
echo "Redémarrage des services OpenHIM recommandé :"
echo "  ./scripts/stop.sh && ./scripts/start.sh"