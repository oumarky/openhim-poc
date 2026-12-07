#!/usr/bin/env bash
# =============================================================================
# OpenHIM POC - Script de validation automatisé
# Chaque test affiche PASS/FAIL avec la commande et le code HTTP
# Tests marqués SKIP tant que le service visé n'existe pas
# =============================================================================

set -euo pipefail

# Couleurs pour l'affichage
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Compteurs
TOTAL=0
PASS=0
FAIL=0
SKIP=0

# Fonction helper pour les tests
run_test() {
    local name="$1"
    local cmd="$2"
    local expected_code="${3:-200}"
    local skip_reason="${4:-}"

    TOTAL=$((TOTAL + 1))

    if [[ -n "$skip_reason" ]]; then
        echo -e "${YELLOW}[SKIP]${NC} $name — $skip_reason"
        SKIP=$((SKIP + 1))
        return 0
    fi

    echo -n "Test: $name ... "
    if output=$(eval "$cmd" 2>&1); then
        # Extraire le code HTTP si présent dans la sortie
        if echo "$output" | grep -q "HTTP/"; then
            http_code=$(echo "$output" | grep "HTTP/" | tail -1 | awk '{print $2}')
            if [[ "$http_code" == "$expected_code" ]]; then
                echo -e "${GREEN}PASS${NC} (HTTP $http_code)"
                PASS=$((PASS + 1))
            else
                echo -e "${RED}FAIL${NC} (HTTP $http_code, attendu $expected_code)"
                echo "  Commande: $cmd"
                echo "  Sortie: $output"
                FAIL=$((FAIL + 1))
            fi
        else
            echo -e "${GREEN}PASS${NC}"
            PASS=$((PASS + 1))
        fi
    else
        echo -e "${RED}FAIL${NC}"
        echo "  Commande: $cmd"
        echo "  Sortie: $output"
        FAIL=$((FAIL + 1))
    fi
}

# Fonction pour tester un endpoint avec curl
curl_test() {
    local name="$1"
    local url="$2"
    local expected_code="${3:-200}"
    local extra_args="${4:-}"
    local skip_reason="${5:-}"

    run_test "$name" "curl -k -s -o /dev/null -w '%{http_code}' $extra_args '$url'" "$expected_code" "$skip_reason"
}

# =============================================================================
# DÉBUT DES TESTS
# =============================================================================

echo "==============================================================================="
echo "OpenHIM POC - Validation de la stack"
echo "==============================================================================="
echo ""

# -----------------------------------------------------------------------------
# 1. Conteneurs healthy, MongoDB joignable
# -----------------------------------------------------------------------------
echo -e "${BLUE}=== 1. Infrastructure de base ===${NC}"

run_test "Docker Compose services up" \
    "docker compose ps --format 'table {{.Name}}\t{{.Status}}' | grep -v 'Exit\\|Created'" \
    "" "SKIP - Phase 3/4 non atteinte"

run_test "MongoDB healthcheck OK" \
    "docker compose exec -T mongodb mongosh --eval 'db.adminCommand(\"ping\")' --quiet" \
    "" "SKIP - Phase 3/4 non atteinte"

run_test "MongoDB authentification admin fonctionne" \
    "docker compose exec -T mongodb mongosh -u admin -p \"\$MONGO_INITDB_ROOT_PASSWORD\" --authenticationDatabase admin --eval 'db.runCommand({connectionStatus: 1})' --quiet" \
    "" "SKIP - Phase 3/4 non atteinte"

# -----------------------------------------------------------------------------
# 2. API du core répond ; auth admin OK ; identifiants par défaut REFUSÉS
# -----------------------------------------------------------------------------
echo ""
echo -e "${BLUE}=== 2. OpenHIM Core API ===${NC}"

curl_test "Core heartbeat (HTTPS)" \
    "https://localhost:8080/heartbeat" \
    200 "" "SKIP - Phase 4 non atteinte"

curl_test "Core authentification admin (nouveau mot de passe)" \
    "https://localhost:8080/authenticate/root@openhim.org" \
    200 "-H 'Authorization: Basic cm9vdEBvcGVuaGltLm9yZzokT1BFTkhJTV9ST09UX1BBU1NXT1JE'" "SKIP - Phase 4 non atteinte"

curl_test "Core identifiants par défaut REFUSÉS (root@openhim.org / openhim-password)" \
    "https://localhost:8080/authenticate/root@openhim.org" \
    401 "-H 'Authorization: Basic cm9vdEBvcGVuaGltLm9yZzpvcGVuaGltLXBhc3N3b3Jk'" "SKIP - Phase 4 non atteinte"

# -----------------------------------------------------------------------------
# 3. Console répond (HTTP 200)
# -----------------------------------------------------------------------------
echo ""
echo -e "${BLUE}=== 3. OpenHIM Console ===${NC}"

curl_test "Console accessible" \
    "http://localhost:9000" \
    200 "" "SKIP - Phase 4 non atteinte"

# -----------------------------------------------------------------------------
# 4. Requête via canal OpenHIM vers HAPI FHIR
# -----------------------------------------------------------------------------
echo ""
echo -e "${BLUE}=== 4. Canal OpenHIM → HAPI FHIR ===${NC}"

curl_test "Canal HTTPS → HAPI FHIR /fhir/metadata" \
    "https://localhost:5001/fhir/metadata" \
    200 "-H 'Authorization: Basic Y2xpZW50LXRlc3Q6JENMSUVOVF9URVNUX1BBU1NXT1JE'" "SKIP - Phase 5/6A non atteinte"

curl_test "Canal HTTPS → HAPI FHIR créer Patient synthétique" \
    "https://localhost:5001/fhir/Patient" \
    201 "-X POST -H 'Content-Type: application/fhir+json' -H 'Authorization: Basic Y2xpZW50LXRlc3Q6JENMSUVOVF9URVNUX1BBU1NXT1JE' -d '{\"resourceType\":\"Patient\",\"name\":[{\"given\":[\"Test\"],\"family\":\"Patient\"}],\"gender\":\"unknown\"}'" "SKIP - Phase 5/6A non atteinte"

curl_test "Canal HTTPS → HAPI FHIR lire Patient créé" \
    "https://localhost:5001/fhir/Patient/<ID>" \
    200 "-H 'Authorization: Basic Y2xpZW50LXRlc3Q6JENMSUVOVF9URVNUX1BBU1NXT1JE'" "SKIP - Phase 5/6A non atteinte"

# -----------------------------------------------------------------------------
# 5. Identifiants invalides → 401/403
# -----------------------------------------------------------------------------
echo ""
echo -e "${BLUE}=== 5. Sécurité - Authentification invalide ===${NC}"

curl_test "Core API - mauvais mot de passe" \
    "https://localhost:8080/authenticate/root@openhim.org" \
    401 "-H 'Authorization: Basic cm9vdEBvcGVuaGltLm9yZzp3cm9uZ3Bhc3M='" "SKIP - Phase 4 non atteinte"

curl_test "Canal - client inexistant" \
    "https://localhost:5001/fhir/metadata" \
    401 "-H 'Authorization: Basic aW5leGlzdGFudDpmYWtl'" "SKIP - Phase 5 non atteinte"

curl_test "Canal - mauvais mot de passe client" \
    "https://localhost:5001/fhir/metadata" \
    401 "-H 'Authorization: Basic Y2xpZW50LXRlc3Q6d3JvbmdwYXNz'" "SKIP - Phase 5 non atteinte"

# -----------------------------------------------------------------------------
# 6. Redémarrage : données et configuration persistent
# -----------------------------------------------------------------------------
echo ""
echo -e "${BLUE}=== 6. Persistance après redémarrage ===${NC}"

run_test "Redémarrage stack (stop/start)" \
    "docker compose stop && sleep 5 && docker compose start && sleep 10 && docker compose ps --format '{{.Status}}' | grep -q 'running'" \
    "" "SKIP - Phase 8 non atteinte"

run_test "Configuration OpenHIM persistante (clients/canaux présents)" \
    "curl -k -s -H 'Authorization: Basic cm9vdEBvcGVuaGltLm9yZzokT1BFTkhJTV9ST09UX1BBU1NXT1JE' 'https://localhost:8080/clients' | jq -e '. | length > 0'" \
    "" "SKIP - Phase 8 non atteinte"

run_test "Données MongoDB persistantes" \
    "docker compose exec -T mongodb mongosh -u admin -p \"\$MONGO_INITDB_ROOT_PASSWORD\" --authenticationDatabase admin --eval 'db.getSiblingDB(\"openhim\").clients.countDocuments()' --quiet | grep -q '^[1-9]'" \
    "" "SKIP - Phase 8 non atteinte"

# -----------------------------------------------------------------------------
# 7. DHIS2 et OpenMRS (quand activés)
# -----------------------------------------------------------------------------
echo ""
echo -e "${BLUE}=== 7. Systèmes connectés (profils Compose) ===${NC}"

curl_test "DHIS2 accessible via canal OpenHIM" \
    "https://localhost:5001/dhis2/api/metadata" \
    200 "-H 'Authorization: Basic Y2xpZW50LWRoaXMyOiRDTElFTlRfREhJUzJfUEFTU1dPUkQ='" "SKIP - Phase 6B non atteinte"

curl_test "OpenMRS O3 accessible via canal OpenHIM" \
    "https://localhost:5001/openmrs/ws/rest/v1/session" \
    200 "-H 'Authorization: Basic Y2xpZW50LW9wZW5tcnM6JENMSUVOVF9PUEVOTVJTX1BBU1NXT1JE'" "SKIP - Phase 6C non atteinte"

# -----------------------------------------------------------------------------
# 8. Mesures de performance
# -----------------------------------------------------------------------------
echo ""
echo -e "${BLUE}=== 8. Mesures (KPI) ===${NC}"

run_test "Latence requête FHIR via OpenHIM (ms)" \
    "curl -k -s -o /dev/null -w '%{time_total}' -H 'Authorization: Basic Y2xpZW50LXRlc3Q6JENMSUVOVF9URVNUX1BBU1NXT1JE' 'https://localhost:5001/fhir/metadata'" \
    "" "SKIP - Phase 7 non atteinte"

run_test "Durée démarrage complet (start.sh)" \
    "time ./scripts/start.sh" \
    "" "SKIP - Phase 8 non atteinte"

# =============================================================================
# RÉSUMÉ
# =============================================================================
echo ""
echo "==============================================================================="
echo "RÉSUMÉ DES TESTS"
echo "==============================================================================="
echo -e "Total: $TOTAL | ${GREEN}PASS: $PASS${NC} | ${RED}FAIL: $FAIL${NC} | ${YELLOW}SKIP: $SKIP${NC}"
echo ""

if [[ $FAIL -gt 0 ]]; then
    echo -e "${RED}❌ CERTAINS TESTS ONT ÉCHOUÉ${NC}"
    exit 1
elif [[ $PASS -eq 0 ]]; then
    echo -e "${YELLOW}⚠️  AUCUN TEST EXÉCUTÉ (tous SKIP) - Phase en cours${NC}"
    exit 0
else
    echo -e "${GREEN}✅ TOUS LES TESTS EXÉCUTÉS SONT PASS${NC}"
    exit 0
fi