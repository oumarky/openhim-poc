#!/usr/bin/env bash
# Importe config/openhim-import.json dans OpenHIM via l'API REST (POST /metadata).
# Idempotent : le core met à jour les clients (clientID) et canaux (name) existants.
# Secrets : lus dans .env, jamais affichés ni passés en argument de commande
# (le mot de passe transite par stdin de curl, donc invisible dans `ps`).
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

[[ -f .env ]] || { echo "ERREUR: .env introuvable" >&2; exit 1; }
# shellcheck disable=SC1091
set -a; source .env; set +a

: "${OPENHIM_ROOT_PASSWORD:?OPENHIM_ROOT_PASSWORD absent de .env}"
: "${CLIENT_TEST_TOKEN:?CLIENT_TEST_TOKEN absent de .env}"
API_PORT="${OPENHIM_CORE_API_PORT:-8080}"
API="https://localhost:${API_PORT}"   # certificat auto-signé : -k (limite connue du POC)
ROOT_USER="${OPENHIM_ROOT_USER:-root@openhim.org}"

# Remplace le marqueur par le jeton, dans un fichier temporaire protégé.
TMP="$(mktemp)"; chmod 600 "$TMP"; trap 'rm -f "$TMP"' EXIT
# Mot de passe du compte DHIS2 utilisé par la route (défaut public « district » : risque accepté, voir INSTALL_LOG).
# Surcharger avec DHIS2_ADMIN_PASSWORD dans .env si le mot de passe DHIS2 est changé.
DHIS2_ADMIN_PASSWORD="${DHIS2_ADMIN_PASSWORD:-district}"
# Idem pour OpenMRS (défaut public « Admin123 » : risque accepté par l'utilisateur le 2026-12-09).
OPENMRS_ADMIN_PASSWORD="${OPENMRS_ADMIN_PASSWORD:-Admin123}"
esc() { printf '%s' "$1" | sed -e 's/[\/&|]/\\&/g'; }   # protège / & | pour sed
sed -e "s|__CLIENT_TEST_TOKEN__|$(esc "$CLIENT_TEST_TOKEN")|" \
    -e "s|__DHIS2_ADMIN_PASSWORD__|$(esc "$DHIS2_ADMIN_PASSWORD")|" \
    -e "s|__OPENMRS_ADMIN_PASSWORD__|$(esc "$OPENMRS_ADMIN_PASSWORD")|" \
    config/openhim-import.json > "$TMP"

echo "POST ${API}/metadata"
# La réponse de l'API contient les enregistrements complets (dont customTokenID) :
# on la garde dans un fichier temporaire et on n'affiche que modèle / statut / identifiant.
RESP="$(mktemp)"; chmod 600 "$RESP"; trap 'rm -f "$TMP" "$RESP"' EXIT
code=$(curl -sk -m 30 -o "$RESP" -w '%{http_code}' -X POST "${API}/metadata" \
  -H 'Content-Type: application/json' --data-binary "@${TMP}" \
  -K - <<<"user = \"${ROOT_USER}:${OPENHIM_ROOT_PASSWORD}\"") || true
grep -oE '"model":"[A-Za-z]+"|"status":"[A-Za-z]+"|"uid":"[^"]*"' "$RESP" | paste -sd' ' - | sed 's/"model"/\n"model"/g' | sed '/^$/d' || true
echo "HTTP ${code}"
[[ "$code" == "201" || "$code" == "200" ]] || { echo "ECHEC de l'import" >&2; exit 1; }
