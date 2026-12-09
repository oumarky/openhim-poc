#!/usr/bin/env bash
# =============================================================================
# OpenHIM POC - Validation automatisée (PASS / FAIL / SKIP)
#
# - Chaque test affiche PASS/FAIL, la commande (sans secret) et le code HTTP.
# - Un test reste SKIP tant que le service visé n'existe pas (Phases 6B/6C).
# - Secrets : lus dans .env à l'exécution. Aucun secret dans ce fichier, ni dans
#   les arguments de commande : l'authentification passe par stdin de curl (-K -).
# - VALIDATE_RESTART=1 : ajoute le test de persistance de HAPI (redémarrage, ~1 min).
# =============================================================================
set -uo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."

[[ -f .env ]] || { echo "ERREUR: .env introuvable" >&2; exit 2; }
set -a; source .env; set +a

CORE="https://localhost:${OPENHIM_CORE_API_PORT:-8080}"          # API d'admin (HTTPS, cert auto-signé)
CHAN="http://localhost:${OPENHIM_CHANNEL_HTTP_PORT:-15000}"      # canaux OpenHIM (HTTP, hôte)
HAPI="http://localhost:${HAPI_FHIR_PORT:-8090}"
CONSOLE="http://localhost:${OPENHIM_CONSOLE_PORT:-9000}"
ROOT_USER="${OPENHIM_ROOT_USER:-root@openhim.org}"

GREEN=$'\033[0;32m'; RED=$'\033[0;31m'; YELLOW=$'\033[0;33m'; BLUE=$'\033[0;34m'; NC=$'\033[0m'
TOTAL=0; PASS=0; FAIL=0; SKIP=0; WARN=0
BODY="$(mktemp)"; chmod 600 "$BODY"; trap 'rm -f "$BODY"' EXIT

pass() { TOTAL=$((TOTAL+1)); PASS=$((PASS+1)); echo "${GREEN}[PASS]${NC} $1 — $2"; }
fail() { TOTAL=$((TOTAL+1)); FAIL=$((FAIL+1)); echo "${RED}[FAIL]${NC} $1 — $2"; echo "       commande: $3"; }
skip() { TOTAL=$((TOTAL+1)); SKIP=$((SKIP+1)); echo "${YELLOW}[SKIP]${NC} $1 — $2"; }
section() { echo; echo "${BLUE}=== $1 ===${NC}"; }

# http_test <nom> <code attendu> <libellé de la commande> <ligne d'auth curl|""> <args curl...>
# Le corps de la réponse est gardé dans $BODY (jamais affiché).
LAST_CODE=""; LAST_TIME=""
http_test() {
  local name="$1" expected="$2" label="$3" auth="$4"; shift 4
  local out
  if [[ -n "$auth" ]]; then
    out=$(curl -sk -m 30 -o "$BODY" -w '%{http_code} %{time_total}' -K - "$@" <<<"$auth") || true
  else
    out=$(curl -sk -m 30 -o "$BODY" -w '%{http_code} %{time_total}' "$@") || true
  fi
  LAST_CODE="${out%% *}"; LAST_TIME="${out##* }"
  if [[ "$LAST_CODE" == "$expected" ]]; then pass "$name" "HTTP $LAST_CODE"
  else fail "$name" "HTTP $LAST_CODE (attendu $expected)" "$label"; fi
}

# Lignes d'authentification pour curl -K (jamais en argument de commande)
AUTH_ROOT="user = \"${ROOT_USER}:${OPENHIM_ROOT_PASSWORD:-}\""
AUTH_DEFAULT="user = \"${ROOT_USER}:openhim-password\""        # mot de passe par défaut public d'OpenHIM
AUTH_TOKEN="header = \"Authorization: Custom ${CLIENT_TEST_TOKEN:-}\""
AUTH_BAD="header = \"Authorization: Custom jeton-invalide\""

echo "==============================================================================="
echo " OpenHIM POC - Validation  ($(date -u +%Y-%m-%dT%H:%M:%SZ))"
echo "==============================================================================="

# -----------------------------------------------------------------------------
section "1. Conteneurs et MongoDB"
# -----------------------------------------------------------------------------
STATUS="$(docker compose ps --format '{{.Service}}|{{.Status}}' 2>&1)"
if grep -q '(unhealthy)' <<<"$STATUS"; then
  fail "Aucun conteneur unhealthy" "au moins un conteneur unhealthy" "docker compose ps"
else pass "Aucun conteneur unhealthy" "docker compose ps"; fi
for s in mongodb openhim-core openhim-console; do
  if grep -E "^${s}\|.*\(healthy\)" <<<"$STATUS" >/dev/null; then pass "$s healthy" "docker compose ps"
  else fail "$s healthy" "pas healthy" "docker compose ps"; fi
done
r=$(docker compose exec -T mongodb mongosh --quiet --eval 'db.runCommand({ping:1}).ok' 2>&1 | tail -1)
[[ "$r" == "1" ]] && pass "MongoDB joignable (ping)" "mongosh ping=1" || fail "MongoDB joignable (ping)" "réponse: $r" "docker compose exec mongodb mongosh ping"
r=$(docker compose exec -T -e MP="${MONGO_INITDB_ROOT_PASSWORD:-}" mongodb sh -c 'mongosh -u "${MONGO_INITDB_ROOT_USERNAME:-admin}" -p "$MP" --authenticationDatabase admin --quiet --eval "db.runCommand({connectionStatus:1}).ok"' 2>&1 | tail -1)
[[ "$r" == "1" ]] && pass "MongoDB authentification admin" "connectionStatus ok=1" || fail "MongoDB authentification admin" "réponse: $r" "docker compose exec mongodb mongosh -u admin"

# -----------------------------------------------------------------------------
section "2. API du core : heartbeat, auth admin, identifiants par défaut refusés"
# -----------------------------------------------------------------------------
http_test "Core heartbeat (HTTPS)" 200 "curl -k $CORE/heartbeat" "" "$CORE/heartbeat"
http_test "Core auth admin OK (GET /channels)" 200 "curl -k -u <root> $CORE/channels" "$AUTH_ROOT" "$CORE/channels"
http_test "Core sans authentification refusé" 401 "curl -k $CORE/channels" "" "$CORE/channels"
http_test "Core identifiants PAR DÉFAUT refusés" 401 "curl -k -u root@openhim.org:<défaut> $CORE/channels" "$AUTH_DEFAULT" "$CORE/channels"

# -----------------------------------------------------------------------------
section "3. Console"
# -----------------------------------------------------------------------------
http_test "Console accessible" 200 "curl $CONSOLE/" "" "$CONSOLE/"

# -----------------------------------------------------------------------------
section "4. Canal OpenHIM → HAPI FHIR (client-test, jeton Custom)"
# -----------------------------------------------------------------------------
http_test "HAPI FHIR direct /fhir/metadata" 200 "curl $HAPI/fhir/metadata" "" "$HAPI/fhir/metadata"
http_test "Canal: GET /fhir/metadata" 200 "curl -H 'Authorization: Custom <jeton>' $CHAN/fhir/metadata" "$AUTH_TOKEN" "$CHAN/fhir/metadata"
LAT_MS="$(awk -v t="$LAST_TIME" 'BEGIN{printf "%.0f", t*1000}')"
http_test "Canal: POST Patient synthétique" 201 "curl -X POST -H 'Authorization: Custom <jeton>' $CHAN/fhir/Patient" "$AUTH_TOKEN" \
  -X POST -H 'Content-Type: application/fhir+json' \
  --data-binary '{"resourceType":"Patient","active":true,"name":[{"family":"Synthetique","given":["Validation"]}],"gender":"other","birthDate":"1990-01-01"}' \
  "$CHAN/fhir/Patient"
PID="$(grep -oE '"id" *: *"[0-9]+"' "$BODY" | head -1 | grep -oE '[0-9]+' || true)"
if [[ -n "$PID" ]]; then
  http_test "Canal: GET Patient/$PID (lecture)" 200 "curl -H 'Authorization: Custom <jeton>' $CHAN/fhir/Patient/$PID" "$AUTH_TOKEN" "$CHAN/fhir/Patient/$PID"
else skip "Canal: GET Patient (lecture)" "aucun id retourné par le POST"; fi
TX=$(curl -sk -m 30 -K - "$CORE/transactions?filterLimit=20&filterPage=0" <<<"$AUTH_ROOT" | grep -c '"/fhir/' || true)
[[ "${TX:-0}" -ge 1 ]] && pass "Transactions /fhir/* visibles dans le journal du core" "$TX occurrence(s)" || fail "Transactions visibles dans le journal" "aucune" "GET /transactions"

# -----------------------------------------------------------------------------
section "5. Sécurité : authentification invalide"
# -----------------------------------------------------------------------------
http_test "Canal sans jeton refusé" 401 "curl $CHAN/fhir/metadata" "" "$CHAN/fhir/metadata"
http_test "Canal jeton invalide refusé" 401 "curl -H 'Authorization: Custom <invalide>' $CHAN/fhir/metadata" "$AUTH_BAD" "$CHAN/fhir/metadata"

# -----------------------------------------------------------------------------
section "6. Persistance après redémarrage"
# -----------------------------------------------------------------------------
if [[ "${VALIDATE_RESTART:-0}" == "1" && -n "${PID:-}" ]]; then
  docker compose restart hapi-fhir >/dev/null 2>&1
  for _ in $(seq 1 30); do c=$(curl -s -m 5 -o /dev/null -w '%{http_code}' "$HAPI/fhir/metadata" || true); [[ "$c" == "200" ]] && break; sleep 10; done
  http_test "HAPI: Patient/$PID toujours présent après redémarrage" 200 "curl -H 'Authorization: Custom <jeton>' $CHAN/fhir/Patient/$PID" "$AUTH_TOKEN" "$CHAN/fhir/Patient/$PID"
else
  skip "HAPI: persistance après redémarrage" "lancer avec VALIDATE_RESTART=1 (~1 min)"
fi
skip "Redémarrage complet de la stack" "Phase 8 non atteinte"

# -----------------------------------------------------------------------------
section "7. DHIS2 et OpenMRS (quand activés)"
# -----------------------------------------------------------------------------
DHIS2_DIRECT="http://localhost:${DHIS2_PORT:-8085}"
http_test "DHIS2 direct /api/ping" 200 "curl $DHIS2_DIRECT/api/ping" "" "$DHIS2_DIRECT/api/ping"
http_test "DHIS2 via canal: GET /dhis2/api/ping" 200 "curl -H 'Authorization: Custom <jeton>' $CHAN/dhis2/api/ping" "$AUTH_TOKEN" "$CHAN/dhis2/api/ping"
http_test "DHIS2 via canal sans jeton refusé" 401 "curl $CHAN/dhis2/api/ping" "" "$CHAN/dhis2/api/ping"
# Mot de passe par défaut PUBLIC de DHIS2 : doit être refusé une fois changé
# RISQUE ACCEPTÉ par l'utilisateur (2026-12-09) : DHIS2 garde admin/district (POC local, 127.0.0.1).
# Le test reste visible : WARN tant que le défaut est actif, PASS dès qu'il est refusé.
dc=$(curl -s -m 15 -o /dev/null -w '%{http_code}' -K - "$DHIS2_DIRECT/api/me" <<<"user = \"admin:district\"" || true)
if [[ "$dc" == "401" ]]; then pass "DHIS2 identifiants PAR DÉFAUT refusés (admin/district)" "HTTP 401"
else WARN=$((WARN+1)); echo "${YELLOW}[WARN]${NC} DHIS2 mot de passe PAR DÉFAUT encore actif (admin/district), HTTP $dc — risque accepté, à changer avant tout usage hors POC"; fi
http_test "DHIS2 via canal: GET /dhis2/api/me (identifiants de route)" 200 "curl -H 'Authorization: Custom <jeton>' $CHAN/dhis2/api/me" "$AUTH_TOKEN" "$CHAN/dhis2/api/me"
OMRS_DIRECT="http://localhost:${OPENMRS_PORT:-8081}"
http_test "OpenMRS direct (gateway) /openmrs/ws/rest/v1/session" 200 "curl $OMRS_DIRECT/openmrs/ws/rest/v1/session" "" "$OMRS_DIRECT/openmrs/ws/rest/v1/session"
grep -q authenticated "$BODY" && pass "OpenMRS /session renvoie le JSON attendu" "champ authenticated présent" || fail "OpenMRS /session renvoie le JSON attendu" "champ authenticated absent" "curl $OMRS_DIRECT/openmrs/ws/rest/v1/session"
http_test "OpenMRS via canal: GET /openmrs/ws/rest/v1/session" 200 "curl -H 'Authorization: Custom <jeton>' $CHAN/openmrs/ws/rest/v1/session" "$AUTH_TOKEN" "$CHAN/openmrs/ws/rest/v1/session"
http_test "OpenMRS via canal sans jeton refusé" 401 "curl $CHAN/openmrs/ws/rest/v1/session" "" "$CHAN/openmrs/ws/rest/v1/session"
http_test "OpenMRS interface O3 (SPA) via la gateway" 200 "curl -L $OMRS_DIRECT/openmrs/spa/home" "" -L "$OMRS_DIRECT/openmrs/spa/home"
# Mot de passe par défaut PUBLIC d'OpenMRS : visible tant qu'il est actif (décision utilisateur attendue)
oc=$(curl -s -m 15 -K - "$OMRS_DIRECT/openmrs/ws/rest/v1/session" <<<"user = \"admin:Admin123\"" | grep -oE '"authenticated" *: *(true|false)' || true)
if [[ "$oc" == *false* ]]; then pass "OpenMRS identifiants PAR DÉFAUT refusés (admin/Admin123)" "authenticated:false"
else WARN=$((WARN+1)); echo "${YELLOW}[WARN]${NC} OpenMRS mot de passe PAR DÉFAUT encore actif (admin/Admin123) — à changer ou à accepter explicitement"; fi

# -----------------------------------------------------------------------------
section "8. Mesures"
# -----------------------------------------------------------------------------
echo "Latence GET /fhir/metadata via OpenHIM : ${LAT_MS:-?} ms"

# -----------------------------------------------------------------------------
echo
echo "==============================================================================="
echo "Total: $TOTAL | ${GREEN}PASS: $PASS${NC} | ${RED}FAIL: $FAIL${NC} | ${YELLOW}SKIP: $SKIP | WARN: $WARN${NC}"
echo "==============================================================================="
if   [[ $FAIL -gt 0 ]]; then echo "${RED}CERTAINS TESTS ONT ÉCHOUÉ${NC}"; exit 1
elif [[ $PASS -eq 0 ]]; then echo "${YELLOW}AUCUN TEST EXÉCUTÉ${NC}"; exit 0
else echo "${GREEN}TOUS LES TESTS EXÉCUTÉS SONT PASS${NC}"; exit 0; fi
