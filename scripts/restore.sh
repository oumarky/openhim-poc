#!/usr/bin/env bash
# =============================================================================
# OpenHIM POC - Vérification et restauration d'une sauvegarde de backup.sh
# Usage : ./scripts/restore.sh <dossier_backup> <composant> [--verify | --apply]
#   composant : mongodb | hapi | dhis2 | openmrs | all (all : seulement avec --verify)
#
#   --verify (défaut) : NE TOUCHE PAS aux données en service.
#       mongodb : restauration dans un conteneur MongoDB ÉPHÉMÈRE (sans réseau, supprimé à la
#                 fin) puis comparaison des comptages avec la base en service ;
#       hapi    : archive lisible et fichier H2 présent ;
#       dhis2   : pg_restore --list (table des matières du dump) ;
#       openmrs : gzip valide et instructions CREATE TABLE présentes.
#   --apply : restauration RÉELLE, qui ÉCRASE la base en service. Implémentée pour MongoDB
#       seulement (confirmation interactive « RESTORE »). Autres composants : procédure
#       manuelle dans docs/RESTORE.md. À lancer par l'utilisateur, pas par un agent.
# =============================================================================
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

[[ $# -ge 2 ]] || { sed -n '2,16p' "$0"; exit 1; }
DIR="$1"; COMP="$2"; MODE="${3:---verify}"
[[ -d "$DIR" ]] || die "dossier introuvable : $DIR"
case "$MODE" in --verify|--apply) ;; *) die "mode inconnu : $MODE (--verify ou --apply)";; esac
[[ "$COMP" == "all" && "$MODE" == "--apply" ]] && die "--apply ne s'utilise pas avec « all »"

require_docker
load_env

# Vérifie l'empreinte SHA-256 si le fichier SHA256SUMS existe
check_sum() {
  local f="$1"
  [[ -f "$DIR/SHA256SUMS" ]] || { warn "pas de SHA256SUMS : empreinte non vérifiée"; return 0; }
  ( cd "$DIR" && grep " $f\$" SHA256SUMS | shasum -a 256 -c - >/dev/null 2>&1 ) && ok "$f : empreinte SHA-256 conforme" || die "$f : empreinte SHA-256 NON conforme (fichier altéré ou incomplet)"
}

verify_mongodb() {
  local f="$DIR/mongodb-openhim.archive.gz"; [[ -f "$f" ]] || die "absent : $f"; check_sum mongodb-openhim.archive.gz
  gzip -t "$f" || die "archive gzip corrompue"
  if [[ -f "$DIR/mongodb-openhim_atna.archive.gz" ]]; then check_sum mongodb-openhim_atna.archive.gz; gzip -t "$DIR/mongodb-openhim_atna.archive.gz" || die "archive atna corrompue"; fi
  info "MongoDB : restauration dans un conteneur éphémère (sans réseau, supprimé ensuite)..."
  local restored live
  restored="$(docker run --rm -i --network none mongo:7.0 bash -c '
      mongod --fork --quiet --logpath /tmp/m.log --bind_ip 127.0.0.1 >/dev/null
      mongorestore --quiet --archive --gzip >/tmp/r.log 2>&1 || { cat /tmp/r.log >&2; exit 1; }
      mongosh --quiet --eval "const d=db.getSiblingDB(\"openhim\"); print([\"clients\",\"channels\",\"users\"].map(c=>c+\"=\"+d.getCollection(c).countDocuments()).join(\" \"))"
    ' < "$f")" || die "restauration éphémère en échec"
  info "  restauré  : $restored"
  if service_running mongodb; then
    live="$(docker compose exec -T mongodb sh -c 'mongosh --quiet -u "$MONGO_INITDB_ROOT_USERNAME" -p "$MONGO_INITDB_ROOT_PASSWORD" --authenticationDatabase admin --eval "const d=db.getSiblingDB(\"openhim\"); print([\"clients\",\"channels\",\"users\"].map(c=>c+\"=\"+d.getCollection(c).countDocuments()).join(\" \"))"' 2>/dev/null | tail -1)"
    info "  en service: $live"
    [[ "$restored" == "$live" ]] && ok "MongoDB : comptages identiques (clients/canaux/utilisateurs)" || warn "MongoDB : comptages différents (normal si la config a changé depuis la sauvegarde)"
  fi
  [[ "$restored" == *"channels=0"* ]] && die "MongoDB : aucun canal dans la sauvegarde"
  ok "MongoDB : sauvegarde RESTAURABLE"
}
verify_hapi() {
  local f="$DIR/hapi-h2.tar.gz"; [[ -f "$f" ]] || die "absent : $f"; check_sum hapi-h2.tar.gz
  tar -tzf "$f" | grep -q 'h2' || die "HAPI : aucun fichier H2 dans l'archive"
  ok "HAPI : archive lisible, base H2 présente ($(tar -tzf "$f" | grep -c .) entrées)"
}
verify_dhis2() {
  local f="$DIR/dhis2.pgdump"; [[ -f "$f" ]] || die "absent : $f"; check_sum dhis2.pgdump
  service_running dhis2-db || die "dhis2-db arrêté : pg_restore --list nécessite le conteneur"
  local n; n="$(docker compose exec -T dhis2-db pg_restore --list < "$f" | grep -c 'TABLE DATA' || true)"
  [[ "$n" -gt 100 ]] && ok "DHIS2 : dump lisible, $n tables avec données" || die "DHIS2 : dump suspect ($n tables)"
}
verify_openmrs() {
  local f="$DIR/openmrs.sql.gz"; [[ -f "$f" ]] || die "absent : $f"; check_sum openmrs.sql.gz
  gzip -t "$f" || die "OpenMRS : gzip corrompu"
  local n; n="$(gzip -dc "$f" | grep -c '^CREATE TABLE' || true)"
  [[ "$n" -gt 100 ]] && ok "OpenMRS : dump lisible, $n tables" || die "OpenMRS : dump suspect ($n tables)"
}

apply_mongodb() {
  local f="$DIR/mongodb-openhim.archive.gz" a="$DIR/mongodb-openhim_atna.archive.gz"
  [[ -f "$f" ]] || die "absent : $f"
  service_running mongodb || die "MongoDB doit tourner (./scripts/start.sh core)"
  warn "Cette opération ÉCRASE la base openhim (et openhim_atna si présente dans la sauvegarde) en service"
  read -r -p "Tapez exactement RESTORE pour confirmer : " CONFIRM
  [[ "$CONFIRM" == "RESTORE" ]] || die "Annulé."
  docker compose exec -T mongodb sh -c 'exec mongorestore --username "$MONGO_INITDB_ROOT_USERNAME" --password "$MONGO_INITDB_ROOT_PASSWORD" --authenticationDatabase admin --nsInclude "openhim.*" --drop --archive --gzip' < "$f"
  if [[ -f "$a" ]]; then
    docker compose exec -T mongodb sh -c 'exec mongorestore --username "$MONGO_INITDB_ROOT_USERNAME" --password "$MONGO_INITDB_ROOT_PASSWORD" --authenticationDatabase admin --nsInclude "openhim_atna.*" --drop --archive --gzip' < "$a"
  fi
  ok "MongoDB restauré. Redémarrer le core : docker compose restart openhim-core"
}

case "$MODE:$COMP" in
  --verify:mongodb) verify_mongodb ;;
  --verify:hapi)    verify_hapi ;;
  --verify:dhis2)   verify_dhis2 ;;
  --verify:openmrs) verify_openmrs ;;
  --verify:all)     for c in mongodb hapi dhis2 openmrs; do "verify_$c"; done ;;
  --apply:mongodb)  apply_mongodb ;;
  --apply:*)        die "--apply n'est implémenté que pour mongodb. Procédure manuelle pour $COMP : docs/RESTORE.md" ;;
  *)                die "composant inconnu : $COMP" ;;
esac
