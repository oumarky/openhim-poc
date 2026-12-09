#!/usr/bin/env bash
# Génère config/dhis.conf (monté en lecture seule sur /opt/dhis2/dhis.conf) à partir de .env.
# - Fichier en chmod 600, ignoré par Git (.gitignore) et refusé par le hook pre-commit.
# - Aucune valeur secrète affichée : seules les CLÉS du fichier généré sont listées.
# - Idempotent : réécrit le fichier à chaque exécution.
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

[[ -f .env ]] || { echo "ERREUR: .env introuvable" >&2; exit 1; }
set -a; source .env; set +a
: "${DHIS2_DATABASE:?DHIS2_DATABASE absent de .env}"
: "${DHIS2_USERNAME:?DHIS2_USERNAME absent de .env}"
: "${DHIS2_DB_PASSWORD:?DHIS2_DB_PASSWORD absent de .env}"

umask 077
TMP="$(mktemp config/.dhis.conf.XXXXXX)"
trap 'rm -f "$TMP"' EXIT

# Clés dhis.conf classiques de DHIS2 (Tomcat). À confirmer par le démarrage réel (logs).
cat > "$TMP" <<EOF
# Généré par scripts/gen-dhis-conf.sh - NE PAS VERSIONNER (contient un mot de passe)
connection.dialect = org.hibernate.dialect.PostgreSQLDialect
connection.driver_class = org.postgresql.Driver
connection.url = jdbc:postgresql://dhis2-db:5432/${DHIS2_DATABASE}
connection.username = ${DHIS2_USERNAME}
connection.password = ${DHIS2_DB_PASSWORD}
connection.schema = update
EOF

chmod 600 "$TMP"
mv "$TMP" config/dhis.conf
trap - EXIT
echo "config/dhis.conf généré ($(wc -l < config/dhis.conf | tr -d ' ') lignes, droits $(stat -f '%Lp' config/dhis.conf))"
echo "clés : $(grep -vE '^#|^$' config/dhis.conf | cut -d= -f1 | tr -d ' ' | paste -sd',' -)"
