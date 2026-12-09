#!/usr/bin/env bash
# =============================================================================
# OpenHIM POC - Sauvegarde horodatée des 4 bases dans backups/<AAAAMMJJThhmmssZ>/
# Usage : ./scripts/backup.sh [mongodb] [hapi] [dhis2] [openmrs]   (sans argument : les 4)
#
#   mongodb : mongodump, une archive par base (openhim : clients, canaux, transactions ; openhim_atna)
#   hapi    : copie du volume H2 (base FICHIER). HAPI est ARRÊTÉ pendant la copie pour
#             garantir un fichier cohérent (~1-2 min d'indisponibilité), puis redémarré.
#   dhis2   : pg_dump au format custom (PostgreSQL)
#   openmrs : mysqldump --single-transaction (MySQL), compressé
#
# Sécurité : dossier 700, fichiers 600, jamais versionnés (backups/ est dans .gitignore et
# refusé par le hook pre-commit). Les identifiants sont lus DANS les conteneurs : aucun mot de
# passe ne transite par l'hôte. Le fichier .env (secrets) n'est PAS sauvegardé : à conserver
# séparément dans un endroit sûr, sans lui les dumps ne servent à rien pour une réinstallation.
# =============================================================================
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

COMPONENTS="${*:-mongodb hapi dhis2 openmrs}"
for c in $COMPONENTS; do
  case "$c" in mongodb|hapi|dhis2|openmrs) ;; *) die "composant inconnu : $c (mongodb hapi dhis2 openmrs)";; esac
done

require_docker
load_env
umask 077
STAMP="$(date -u +%Y%m%dT%H%M%SZ)"
DEST="$ROOT_DIR/backups/$STAMP"
mkdir -p "$DEST"; chmod 700 "$ROOT_DIR/backups" "$DEST"
FAILED=""; HAPI_STOPPED=0
# Quoi qu'il arrive, ne pas laisser HAPI arrêté
trap 'if [[ "$HAPI_STOPPED" == "1" ]]; then docker compose start hapi-fhir >/dev/null 2>&1 || true; fi' EXIT

# dump <composant> <fichier> <fonction> : stdout de la fonction -> <fichier>.part puis renommage atomique
dump() {
  local name="$1" file="$2" fn="$3"
  if "$fn" > "$DEST/$file.part" 2> "$DEST/$name.log"; then
    mv "$DEST/$file.part" "$DEST/$file"
    ok "$name -> $file ($(du -h "$DEST/$file" | cut -f1))"
  else
    rm -f "$DEST/$file.part"; warn "$name : ÉCHEC (voir $DEST/$name.log)"; FAILED="$FAILED $name"
  fi
}

# Les identifiants sont lus dans l'environnement du conteneur (sh -c '... "$VAR" ...') : aucune valeur côté hôte.
# mongodump : --db ne prend qu'UNE base (--nsInclude n'existe que pour mongorestore) -> une archive par base
b_mongodb()      { docker compose exec -T mongodb sh -c 'exec mongodump --username "$MONGO_INITDB_ROOT_USERNAME" --password "$MONGO_INITDB_ROOT_PASSWORD" --authenticationDatabase admin --db openhim --archive --gzip'; }
b_mongodb_atna() { docker compose exec -T mongodb sh -c 'exec mongodump --username "$MONGO_INITDB_ROOT_USERNAME" --password "$MONGO_INITDB_ROOT_PASSWORD" --authenticationDatabase admin --db openhim_atna --archive --gzip'; }
b_dhis2()   { docker compose exec -T dhis2-db sh -c 'exec pg_dump -U "$POSTGRES_USER" -d "$POSTGRES_DB" -Fc'; }
b_openmrs() { docker compose exec -T openmrs-db sh -c 'MYSQL_PWD="$MYSQL_PASSWORD" exec mysqldump -u "$MYSQL_USER" --single-transaction --routines --triggers --no-tablespaces "$MYSQL_DATABASE"' | gzip -c; }
b_hapi()    { docker run --rm --network none -v "${COMPOSE_PROJECT_NAME}-hapi-data:/data:ro" busybox:1.37 tar czf - -C /data .; }

info "=== Sauvegarde -> backups/$STAMP ($COMPONENTS) ==="
for c in $COMPONENTS; do
  case "$c" in
    mongodb)
      if service_running mongodb; then
        dump mongodb mongodb-openhim.archive.gz b_mongodb
        dump mongodb-atna mongodb-openhim_atna.archive.gz b_mongodb_atna
      else warn "mongodb : service arrêté"; FAILED="$FAILED mongodb"; fi ;;
    dhis2)   service_running dhis2-db  && dump dhis2 dhis2.pgdump b_dhis2           || { warn "dhis2 : base arrêtée";   FAILED="$FAILED dhis2"; } ;;
    openmrs) service_running openmrs-db && dump openmrs openmrs.sql.gz b_openmrs    || { warn "openmrs : base arrêtée"; FAILED="$FAILED openmrs"; } ;;
    hapi)
      if service_running hapi-fhir; then
        info "HAPI : arrêt temporaire pour une copie cohérente de la base H2..."
        docker compose stop hapi-fhir >/dev/null; HAPI_STOPPED=1
        dump hapi hapi-h2.tar.gz b_hapi
        docker compose start hapi-fhir >/dev/null; HAPI_STOPPED=0
        # Ne pas rendre la main tant que HAPI ne répond pas (sinon l'appelant le trouve encore en démarrage)
        info "HAPI redémarré, attente de /fhir/metadata (max 240 s)..."
        W0="$(date +%s)"
        until curl -fs -o /dev/null -m 5 "http://localhost:${HAPI_FHIR_PORT:-8090}/fhir/metadata"; do
          (( $(date +%s) - W0 >= 240 )) && { warn "HAPI pas encore prêt après 240 s (la sauvegarde est faite)"; break; }
          sleep 5
        done
      else warn "hapi : service arrêté"; FAILED="$FAILED hapi"; fi ;;
  esac
done

# Empreintes SHA-256 des fichiers produits (hors .log)
( cd "$DEST" && for f in *; do case "$f" in *.log|SHA256SUMS) ;; *) shasum -a 256 "$f";; esac; done > SHA256SUMS ) || true
chmod 600 "$DEST"/* 2>/dev/null || true

echo
if [[ -n "$FAILED" ]]; then
  warn "Sauvegarde INCOMPLÈTE, échecs :$FAILED"; echo "Dossier : $DEST"; exit 1
fi
ok "Sauvegarde complète : $DEST"
ls -l "$DEST" | sed -n '2,$p' | awk '{print "  "$5"\t"$9}'
echo
echo "Vérifier sans rien écraser : ./scripts/restore.sh backups/$STAMP <composant> --verify"
echo "RAPPEL : .env (secrets) n'est pas dans la sauvegarde : le conserver séparément."
