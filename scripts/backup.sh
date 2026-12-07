#!/usr/bin/env bash
# =============================================================================
# OpenHIM POC - Sauvegarde MongoDB (mongodump horodaté)
# Usage: ./scripts/backup.sh
# Restauration: ./scripts/restore.sh <fichier_backup>
# =============================================================================

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(dirname "$SCRIPT_DIR")"
cd "$PROJECT_ROOT"

GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

# Charger .env
if [[ ! -f .env ]]; then
    echo -e "${YELLOW}⚠️  .env manquant${NC}"
    exit 1
fi
set -a
source .env
set +a

TIMESTAMP=$(date -u +"%Y%m%dT%H%M%SZ")
BACKUP_DIR="$PROJECT_ROOT/backups"
BACKUP_FILE="$BACKUP_DIR/mongodb-${TIMESTAMP}.gz"

mkdir -p "$BACKUP_DIR"

echo -e "${BLUE}=== Sauvegarde MongoDB ===${NC}"
echo "Fichier: $BACKUP_FILE"
echo "Base: openhim + openhim_atna"
echo ""

# Vérifier que MongoDB tourne
if ! docker compose ps mongodb --format '{{.Status}}' | grep -q 'running'; then
    echo -e "${YELLOW}⚠️  MongoDB n'est pas en cours d'exécution. Démarrage...${NC}"
    docker compose start mongodb
    sleep 5
fi

# Mongodump des deux bases
echo "Dump de 'openhim'..."
docker compose exec -T mongodb mongodump \
    -u admin -p "$MONGO_INITDB_ROOT_PASSWORD" \
    --authenticationDatabase admin \
    --db openhim \
    --archive --gzip > "$BACKUP_FILE.openhim.gz"

echo "Dump de 'openhim_atna'..."
docker compose exec -T mongodb mongodump \
    -u admin -p "$MONGO_INITDB_ROOT_PASSWORD" \
    --authenticationDatabase admin \
    --db openhim_atna \
    --archive --gzip > "$BACKUP_FILE.atna.gz"

# Combiner en une seule archive (optionnel, ici on garde séparé)
echo ""
echo -e "${GREEN}✅ Sauvegarde terminée${NC}"
echo "Fichiers créés :"
ls -lh "$BACKUP_FILE".*
echo ""
echo "Pour restaurer :"
echo "  ./scripts/restore.sh $BACKUP_FILE.openhim.gz $BACKUP_FILE.atna.gz"