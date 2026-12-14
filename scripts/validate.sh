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

# --- 4b. Canal dédié HAPI Observation et moindre privilège (priorité des canaux) ---
# Les canaux "HAPI FHIR" (^/fhir(/.*)?$) et "HAPI Observation" (^/fhir/Observation(/.*)?$)
# se chevauchent : le core choisit le premier par PRIORITÉ, sans regarder le client.
# client-obs (rôle obs-client) : Basic (Client ID + mot de passe). Mot de passe : CLIENT_OBS_PASSWORD dans .env
# (défini par l'utilisateur dans la console). Sans lui, les tests de client-obs sont SKIP.
# L'Observation de test est créée directement dans HAPI (graine synthétique, hors canal).
OID=""
if [[ -n "${PID:-}" ]]; then
  http_test "HAPI direct: POST Observation synthétique (graine)" 201 "curl -X POST $HAPI/fhir/Observation" "" \
    -X POST -H 'Content-Type: application/fhir+json' \
    --data-binary "{\"resourceType\":\"Observation\",\"status\":\"final\",\"code\":{\"text\":\"Validation\"},\"subject\":{\"reference\":\"Patient/$PID\"},\"valueQuantity\":{\"value\":1,\"unit\":\"kg\"}}" \
    "$HAPI/fhir/Observation"
  OID="$(grep -oE '"id" *: *"[0-9]+"' "$BODY" | head -1 | grep -oE '[0-9]+' || true)"
fi
if [[ -n "$OID" && -n "${CLIENT_OBS_PASSWORD:-}" ]]; then
  AUTH_OBS="user = \"client-obs:${CLIENT_OBS_PASSWORD}\""
  http_test "client-obs: GET Observation/$OID via canal HAPI Observation" 200 "curl -u client-obs:<mdp> $CHAN/fhir/Observation/$OID" "$AUTH_OBS" "$CHAN/fhir/Observation/$OID"
  http_test "client-obs: GET Patient/$PID refusé (moindre privilège)" 401 "curl -u client-obs:<mdp> $CHAN/fhir/Patient/$PID" "$AUTH_OBS" "$CHAN/fhir/Patient/$PID"
else
  skip "client-obs: lecture Observation et refus sur Patient" "CLIENT_OBS_PASSWORD absent de .env ou Observation non créée"
fi
if [[ -n "$OID" ]]; then
  http_test "client-test: GET Observation/$OID refusé (canal dédié prioritaire)" 401 "curl -H 'Authorization: Custom <jeton>' $CHAN/fhir/Observation/$OID" "$AUTH_TOKEN" "$CHAN/fhir/Observation/$OID"
else
  skip "client-test: refus sur Observation" "aucune Observation de test"
fi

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
if [[ "${VALIDATE_RESTART:-0}" == "1" ]]; then
  # Redémarre MongoDB puis le core : la configuration OpenHIM doit venir du volume MongoDB
  docker compose restart mongodb openhim-core >/dev/null 2>&1
  for _ in $(seq 1 40); do c=$(curl -sk -m 5 -o /dev/null -w '%{http_code}' "$CORE/heartbeat" || true); [[ "$c" == "200" ]] && break; sleep 5; done
  CHN=$(curl -sk -m 30 -K - "$CORE/channels" <<<"$AUTH_ROOT" | grep -oE '"name":"(HAPI FHIR|DHIS2|OpenMRS O3)"' | sort -u | wc -l | tr -d ' ')
  [[ "$CHN" -ge 3 ]] && pass "OpenHIM: 3 canaux persistants après redémarrage MongoDB + core" "$CHN/3 canaux" || fail "OpenHIM: canaux persistants" "$CHN/3 trouvés" "docker compose restart mongodb openhim-core; GET /channels"
  curl -sk -m 30 -K - "$CORE/clients" <<<"$AUTH_ROOT" | grep -q '"clientID":"client-test"' && pass "OpenHIM: client-test persistant après redémarrage" "présent" || fail "OpenHIM: client-test persistant" "absent" "GET /clients"
  http_test "Canal fonctionne après redémarrage (jeton conservé)" 200 "curl -H 'Authorization: Custom <jeton>' $CHAN/fhir/metadata" "$AUTH_TOKEN" "$CHAN/fhir/metadata"
else
  skip "OpenHIM: configuration persistante après redémarrage" "lancer avec VALIDATE_RESTART=1"
fi
START_DUR=""
if [[ "${VALIDATE_FULL_RESTART:-0}" == "1" ]]; then
  # Arrêt complet puis start.sh (attend que TOUS les services soient prêts) : durée mesurée par start.sh
  ./scripts/stop.sh >/dev/null 2>&1
  START_OUT="$(./scripts/start.sh 2>&1)"; START_RC=$?
  START_DUR="$(grep -oE '^DUREE_DEMARRAGE_S=[0-9]+' <<<"$START_OUT" | cut -d= -f2 || true)"
  if [[ $START_RC -eq 0 && -n "$START_DUR" ]]; then pass "Redémarrage complet : stop.sh puis start.sh (tous services prêts)" "${START_DUR} s"
  else fail "Redémarrage complet : start.sh" "code $START_RC" "./scripts/stop.sh && ./scripts/start.sh"; fi
  [[ -n "${PID:-}" ]] && http_test "Après redémarrage complet : Patient/$PID via canal HAPI" 200 "curl -H 'Authorization: Custom <jeton>' $CHAN/fhir/Patient/$PID" "$AUTH_TOKEN" "$CHAN/fhir/Patient/$PID"
  http_test "Après redémarrage complet : DHIS2 via canal" 200 "curl -H 'Authorization: Custom <jeton>' $CHAN/dhis2/api/ping" "$AUTH_TOKEN" "$CHAN/dhis2/api/ping"
  http_test "Après redémarrage complet : OpenMRS via canal" 200 "curl -H 'Authorization: Custom <jeton>' $CHAN/openmrs/ws/rest/v1/session" "$AUTH_TOKEN" "$CHAN/openmrs/ws/rest/v1/session"
else
  skip "Redémarrage complet de la stack (stop.sh + start.sh)" "lancer avec VALIDATE_FULL_RESTART=1 (~3-5 min)"
fi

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
# RISQUE ACCEPTÉ par l'utilisateur (2026-12-09) : OpenMRS garde admin/Admin123 (POC local, 127.0.0.1).
# Le test reste visible : WARN tant que le défaut est actif, PASS dès qu'il est refusé.
oc=$(curl -s -m 15 -K - "$OMRS_DIRECT/openmrs/ws/rest/v1/session" <<<"user = \"admin:Admin123\"" | grep -oE '"authenticated" *: *(true|false)' || true)
if [[ "$oc" == *false* ]]; then pass "OpenMRS identifiants PAR DÉFAUT refusés (admin/Admin123)" "authenticated:false"
else WARN=$((WARN+1)); echo "${YELLOW}[WARN]${NC} OpenMRS mot de passe PAR DÉFAUT encore actif (admin/Admin123) — risque accepté, à changer avant tout usage hors POC"; fi
http_test "OpenMRS via canal: GET /session avec identifiants de route" 200 "curl -H 'Authorization: Custom <jeton>' $CHAN/openmrs/ws/rest/v1/session" "$AUTH_TOKEN" "$CHAN/openmrs/ws/rest/v1/session"
grep -qE '"authenticated" *: *true' "$BODY" && pass "OpenMRS via canal: session authentifiée (compte de la route)" "authenticated:true" || fail "OpenMRS via canal: session authentifiée" "authenticated:true absent" "GET $CHAN/openmrs/ws/rest/v1/session"

# -----------------------------------------------------------------------------
section "8. Mesures"
# -----------------------------------------------------------------------------
[[ -n "${START_DUR:-}" ]] && echo "Démarrage complet de la stack (start.sh, tous services prêts) : ${START_DUR} s"
echo "1re requête GET /fhir/metadata via OpenHIM : ${LAT_MS:-?} ms (inclut l'échauffement)"
# lat_stats <libellé> <n> <ligne d'auth|""> <url> : n requêtes, temps total en ms
lat_stats() {
  local label="$1" n="$2" auth="$3" url="$4" i t vals=""
  for i in $(seq 1 "$n"); do
    if [[ -n "$auth" ]]; then t=$(curl -sk -m 30 -o /dev/null -w '%{time_total}' -K - "$url" <<<"$auth") || t=0
    else t=$(curl -sk -m 30 -o /dev/null -w '%{time_total}' "$url") || t=0; fi
    vals="$vals $t"
  done
  printf '%s\n' $vals | sort -n | awk -v l="$label" '{a[NR]=$1*1000; s+=$1*1000} END{printf "%-46s n=%d  moyenne=%4.0f ms  médiane=%4.0f ms  min=%4.0f  max=%4.0f\n", l, NR, s/NR, a[int((NR+1)/2)], a[1], a[NR]}'
}
if [[ -n "${PID:-}" ]]; then
  lat_stats "FHIR GET Patient/$PID via OpenHIM (canal)" 20 "$AUTH_TOKEN" "$CHAN/fhir/Patient/$PID"
  lat_stats "FHIR GET Patient/$PID direct HAPI"         20 ""           "$HAPI/fhir/Patient/$PID"
fi
lat_stats "FHIR GET metadata via OpenHIM (canal)"      20 "$AUTH_TOKEN" "$CHAN/fhir/metadata"
lat_stats "FHIR GET metadata direct HAPI"              20 ""           "$HAPI/fhir/metadata"

# -----------------------------------------------------------------------------
echo
echo "==============================================================================="
echo "Total: $TOTAL | ${GREEN}PASS: $PASS${NC} | ${RED}FAIL: $FAIL${NC} | ${YELLOW}SKIP: $SKIP | WARN: $WARN${NC}"
echo "==============================================================================="
if   [[ $FAIL -gt 0 ]]; then echo "${RED}CERTAINS TESTS ONT ÉCHOUÉ${NC}"; exit 1
elif [[ $PASS -eq 0 ]]; then echo "${YELLOW}AUCUN TEST EXÉCUTÉ${NC}"; exit 0
else echo "${GREEN}TOUS LES TESTS EXÉCUTÉS SONT PASS${NC}"; exit 0; fi
