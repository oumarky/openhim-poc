#!/usr/bin/env bash
# =============================================================================
# OpenHIM POC - Démarrage de la stack et attente que TOUS les services soient prêts
# Usage : ./scripts/start.sh [--no-wait] [core|hapi|dhis2|openmrs|relay ...]
#   sans profil : tout (OpenHIM + HAPI + DHIS2 + OpenMRS + relais) ; « core » : OpenHIM seul
# Variable : START_TIMEOUT (secondes, défaut 900)
# Idempotent : relançable sans effet si la stack tourne déjà.
# « Prêt » = healthcheck healthy (core, console, DHIS2, OpenMRS...) ; HAPI (image sans
# shell, donc sans healthcheck) est vérifié par HTTP sur /fhir/metadata.
# =============================================================================
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

WAIT=1; PROFS=""
for a in "$@"; do
  case "$a" in
    --no-wait) WAIT=0 ;;
    -h|--help) sed -n '2,11p' "$0"; exit 0 ;;
    *) PROFS="$PROFS $a" ;;
  esac
done
TIMEOUT="${START_TIMEOUT:-900}"

require_docker
load_env
build_flags $PROFS

info "=== OpenHIM POC - Démarrage (${PROFS:-tous les profils}) ==="
docker compose $PFLAGS config -q || die "docker-compose.yml invalide"

# DHIS2 lit /opt/dhis2/dhis.conf : généré depuis .env s'il manque (fichier 600, hors Git)
case "$PFLAGS" in *dhis2*) [[ -f config/dhis.conf ]] || { info "config/dhis.conf absent : génération"; ./scripts/gen-dhis-conf.sh; } ;; esac

# État du relais : à créer avant Docker pour qu'il appartienne à l'utilisateur courant.
case "$PFLAGS" in *relay*) mkdir -p data/relay ;; esac

T0="$(date +%s)"
docker compose $PFLAGS up -d

if [[ "$WAIT" == "1" ]]; then
  info "Attente des services (max ${TIMEOUT}s)..."
  EXPECTED="$(docker compose $PFLAGS config --services)"
  while :; do
    PS_OUT="$(docker compose $PFLAGS ps -a --format '{{.Service}}|{{.Status}}')"
    PENDING=""
    for s in $EXPECTED; do
      st="$(grep "^${s}|" <<<"$PS_OUT" | head -1 | cut -d'|' -f2 || true)"
      case "$st" in
        "Exited (0)"*) [[ "$s" == "hapi-init" ]] || PENDING="$PENDING $s" ;;   # hapi-init : tâche unique
        *"(healthy)"*) ;;
        *"(health:"*|*"(unhealthy)"*) PENDING="$PENDING $s" ;;
        Up*)
          if [[ "$s" == "hapi-fhir" ]]; then
            curl -fs -o /dev/null -m 5 "http://localhost:${HAPI_FHIR_PORT:-8090}/fhir/metadata" || PENDING="$PENDING $s"
          fi ;;
        *) PENDING="$PENDING $s" ;;
      esac
    done
    [[ -z "$PENDING" ]] && break
    NOW="$(date +%s)"
    (( NOW - T0 >= TIMEOUT )) && die "Délai de ${TIMEOUT}s dépassé, services pas prêts :$PENDING"
    info "  t+$((NOW - T0))s, en attente :$PENDING"
    sleep 10
  done
fi

DUR=$(( $(date +%s) - T0 ))
ok "Stack démarrée en ${DUR}s"
echo "DUREE_DEMARRAGE_S=${DUR}"
echo
echo "URLs (127.0.0.1 uniquement) :"
echo "  OpenHIM Console : http://localhost:${OPENHIM_CONSOLE_PORT:-9000}"
echo "  OpenHIM Core    : https://localhost:${OPENHIM_CORE_API_PORT:-8080}/heartbeat"
echo "  Canal HTTP      : http://localhost:${OPENHIM_CHANNEL_HTTP_PORT:-15000}"
case "$PFLAGS" in *hapi*)    echo "  HAPI FHIR       : http://localhost:${HAPI_FHIR_PORT:-8090}/fhir" ;; esac
case "$PFLAGS" in *dhis2*)   echo "  DHIS2           : http://localhost:${DHIS2_PORT:-8085}" ;; esac
case "$PFLAGS" in *openmrs*) echo "  OpenMRS O3      : http://localhost:${OPENMRS_PORT:-8081}/openmrs/spa" ;; esac
echo
echo "Suite : ./scripts/validate.sh"
