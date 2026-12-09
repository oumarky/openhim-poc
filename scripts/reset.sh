#!/usr/bin/env bash
# =============================================================================
# OpenHIM POC - RESET COMPLET : supprime conteneurs, réseau ET VOLUMES (irréversible)
# À LANCER PAR L'UTILISATEUR dans son terminal, jamais par un agent.
# Usage : ./scripts/reset.sh
# Confirmation interactive : taper exactement « RESET ».
# Conseil : faire ./scripts/backup.sh avant. Après le reset, ./scripts/start.sh recrée tout
# (DHIS2 et OpenMRS réinitialisent leur schéma : plusieurs minutes), puis
# ./scripts/openhim-import.sh recharge clients et canaux.
# =============================================================================
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

require_docker
load_env
PROJECT="${COMPOSE_PROJECT_NAME:-openhim-poc}"
VOLUMES="$(docker volume ls -q --filter "label=com.docker.compose.project=$PROJECT")"

echo "${RED}=============================================================================${NC}"
echo "${RED} RESET COMPLET du projet « $PROJECT » : IRRÉVERSIBLE${NC}"
echo "${RED}=============================================================================${NC}"
echo "Seront supprimés : tous les conteneurs du projet (profils hapi, dhis2, openmrs inclus),"
echo "le réseau du projet, et les volumes suivants (TOUTES les données) :"
if [[ -n "$VOLUMES" ]]; then echo "$VOLUMES" | sed 's/^/  - /'; else echo "  (aucun volume)"; fi
echo
read -r -p "Pour confirmer, tapez exactement RESET : " CONFIRM
[[ "$CONFIRM" == "RESET" ]] || { warn "Annulé : confirmation incorrecte."; exit 1; }

info "Arrêt et suppression des conteneurs et du réseau (tous profils)..."
docker compose --profile '*' down --remove-orphans

if [[ -n "$VOLUMES" ]]; then
  info "Suppression des volumes..."
  for v in $VOLUMES; do docker volume rm "$v" >/dev/null && echo "  supprimé : $v"; done
fi
ok "Reset terminé. Réinstallation : ./scripts/start.sh && ./scripts/openhim-import.sh"
