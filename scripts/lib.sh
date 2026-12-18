#!/usr/bin/env bash
# =============================================================================
# Bibliothèque commune des scripts de cycle de vie. À SOURCER, pas à exécuter.
# Compatible bash 3.2 (macOS) : ni mapfile, ni ${!var}, ni tableau vide sous « set -u ».
# Aucun secret ici : .env est chargé à l'exécution et jamais affiché.
# =============================================================================

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

GREEN=$'\033[0;32m'; RED=$'\033[0;31m'; YELLOW=$'\033[0;33m'; BLUE=$'\033[0;34m'; NC=$'\033[0m'
info() { echo "${BLUE}$*${NC}"; }
ok()   { echo "${GREEN}✔ $*${NC}"; }
warn() { echo "${YELLOW}⚠ $*${NC}" >&2; }
die()  { echo "${RED}✖ $*${NC}" >&2; exit 1; }

require_docker() {
  command -v docker >/dev/null 2>&1 || die "docker introuvable"
  docker info >/dev/null 2>&1 || die "Docker ne répond pas : lancer Docker Desktop"
}

# Charge .env (variables exportées), vérifie ses droits. Ne l'affiche jamais.
load_env() {
  [[ -f .env ]] || die ".env introuvable (copier .env.example, générer les secrets, chmod 600)"
  local perm
  perm="$(stat -f '%Lp' .env 2>/dev/null || stat -c '%a' .env 2>/dev/null || echo '?')"
  [[ "$perm" == "600" ]] || warn ".env a les droits $perm (attendu 600) : chmod 600 .env"
  set -a; source .env; set +a
}

ALL_PROFILES="hapi dhis2 openmrs relay"

# build_flags [profil...] : remplit PFLAGS ("--profile x --profile y").
# Sans argument : tous les profils. « core » : aucun profil (OpenHIM + MongoDB seulement).
build_flags() {
  PFLAGS=""
  local p list="${*:-$ALL_PROFILES}"
  for p in $list; do
    case "$p" in
      core) ;;
      hapi|dhis2|openmrs|relay) PFLAGS="$PFLAGS --profile $p" ;;
      *) die "profil inconnu : $p (valeurs : core hapi dhis2 openmrs relay)" ;;
    esac
  done
}

# service_running <service> : vrai si le conteneur du service est en cours d'exécution
service_running() { docker compose ps --status running --services 2>/dev/null | grep -qx "$1"; }
