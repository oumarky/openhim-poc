#!/usr/bin/env bash
# =============================================================================
# Relais OpenMRS -> OpenHIM -> HAPI FHIR (création de patient, retour de l'ID)
#
# Principe (OpenMRS O3 n'envoie pas ses patients tout seul : le déclencheur est ce relais) :
#   1. GET  /openmrs/ws/fhir2/R4/Patient?_lastUpdated=ge<repère>   (canal OpenMRS O3)
#   2. POST /fhir/Patient + If-None-Exist (pas de doublon)         (canal HAPI FHIR) -> id HAPI
#   3. POST /openmrs/ws/rest/v1/patient/<uuid>/identifier          (canal OpenMRS O3) -> id HAPI noté
#      dans le dossier OpenMRS (si RELAY_IDENTIFIER_TYPE_UUID et RELAY_LOCATION_UUID sont définis)
# Tout passe par les canaux OpenHIM (port HTTP hôte, 127.0.0.1 uniquement).
#
# Usage : bash scripts/relay-openmrs-hapi.sh [--once] [--dry-run] [--service] [--since AAAA-MM-JJThh:mm:ssZ] [--interval N]
#   --dry-run : lit OpenMRS via OpenHIM et affiche des comptes ; n'écrit nulle part (ni HAPI, ni OpenMRS, ni état).
#   --once    : un seul cycle. Sans option : boucle toutes les 30 s (Ctrl+C pour arrêter).
#   --service : mode du service Docker « relay » : continue après une erreur (nouvel essai au cycle suivant)
#               et ne journalise que les cycles utiles.
#   --since   : repère de départ (sinon : maintenant, donc seulement les NOUVEAUX patients).
#
# Variables lues dans l'environnement ou dans .env s'il existe (jamais affichées) :
#   CLIENT_OPENMRS_PASSWORD     secret : mot de passe Basic du client OpenHIM « client-openmrs »
#   RELAY_CLIENT_ID             (défaut client-openmrs)
#   RELAY_CHANNEL_URL           (défaut http://127.0.0.1:$OPENHIM_CHANNEL_HTTP_PORT)
#   RELAY_IDENTIFIER_TYPE_UUID  UUID du type d'identifiant « HAPI FHIR ID » créé dans OpenMRS (non secret)
#   RELAY_LOCATION_UUID         UUID d'un lieu OpenMRS (non secret)
#   OPENHIM_CHANNEL_HTTP_PORT   (défaut 15000)
#
# Sécurité : l'authentification passe par stdin de curl (-K -), jamais en argument. Aucune donnée patient
# ni secret dans les messages. Rien n'est supprimé côté serveurs. Données synthétiques uniquement.
# Erreur : 2 tentatives par appel, puis le cycle est marqué en erreur. Le script s'arrête alors (code 1),
# sauf en mode --service. data/relay/last-ok est daté à chaque cycle sans erreur (healthcheck).
# Compatible bash 3.2 (macOS).
# =============================================================================
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."

usage() { sed -n '2,31p' "$0" | sed 's/^# \{0,1\}//'; }

ONCE=0; DRY=0; SINCE=""; INTERVAL=30; SERVICE=0
while [[ $# -gt 0 ]]; do
  case "$1" in
    --once) ONCE=1 ;;
    --dry-run) DRY=1; ONCE=1 ;;
    --service) SERVICE=1 ;;
    --since) [[ $# -ge 2 ]] || { echo "ERREUR: --since demande une valeur" >&2; exit 2; }; SINCE="$2"; shift ;;
    --interval) [[ $# -ge 2 ]] || { echo "ERREUR: --interval demande une valeur" >&2; exit 2; }; INTERVAL="$2"; shift ;;
    -h|--help) usage; exit 0 ;;
    *) echo "ERREUR: option inconnue: $1" >&2; usage >&2; exit 2 ;;
  esac
  shift
done
[[ -z "$SINCE" || "$SINCE" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z$ ]] \
  || { echo "ERREUR: --since doit être au format AAAA-MM-JJThh:mm:ssZ (UTC)" >&2; exit 2; }
[[ "$INTERVAL" =~ ^[0-9]+$ ]] || { echo "ERREUR: --interval doit être un nombre de secondes" >&2; exit 2; }

# Sur l'hôte : .env. Dans le conteneur « relay » : pas de .env, seules les variables utiles sont transmises.
if [[ -f .env ]]; then set -a; source .env; set +a; fi
[[ -n "${CLIENT_OPENMRS_PASSWORD:-}" ]] \
  || { echo "ERREUR: CLIENT_OPENMRS_PASSWORD absent (à ajouter par vous dans .env, chmod 600)" >&2; exit 2; }

CHAN="${RELAY_CHANNEL_URL:-http://127.0.0.1:${OPENHIM_CHANNEL_HTTP_PORT:-15000}}"
CLIENT_ID="${RELAY_CLIENT_ID:-client-openmrs}"
AUTH="user = \"${CLIENT_ID}:${CLIENT_OPENMRS_PASSWORD}\""
TYPE_UUID="${RELAY_IDENTIFIER_TYPE_UUID:-}"
LOC_UUID="${RELAY_LOCATION_UUID:-}"
WRITEBACK=0; [[ -n "$TYPE_UUID" && -n "$LOC_UUID" ]] && WRITEBACK=1
UUID_RE='^[0-9a-fA-F-]{8,64}$'

STATE="data/relay"; MAP="$STATE/map.tsv"; WMF="$STATE/watermark"
umask 077
mkdir -p "$STATE"; touch "$MAP"
TMP="$(mktemp -d)"
trap 'rm -f "$TMP"/*; rmdir "$TMP" 2>/dev/null || true' EXIT
RESP="$TMP/resp.json"; HDR="$TMP/hdr.txt"; BUNDLE="$TMP/bundle.json"; BODY="$TMP/body.json"; LIST="$TMP/list.tsv"

log() { echo "[$(date -u +%H:%M:%SZ)] $*"; }
now_utc() { date -u +%Y-%m-%dT%H:%M:%SZ; }

# req METHOD URL [args curl...] -> corps dans $RESP, en-têtes dans $HDR, code HTTP dans $CODE
CODE=""
req() {
  local m="$1" u="$2"; shift 2
  CODE=$(curl -s -m 30 -o "$RESP" -D "$HDR" -w '%{http_code}' -K - -X "$m" "$@" "$u" <<<"$AUTH") || CODE=000
}
# req2 : comme req, avec 2 tentatives maximum pour les erreurs serveur ou réseau (5xx, 000)
req2() {
  req "$@"
  case "$CODE" in 5??|000) sleep 2; req "$@" ;; esac
}

# --- Outils JSON (python3 -I : stdlib seule) ---
py_parse_bundle() { python3 -I - "$1" <<'PY'
import json, sys, re, datetime, urllib.parse
b = json.load(open(sys.argv[1]))
def norm(s):
    m = re.match(r'(\d{4})-(\d\d)-(\d\d)T(\d\d):(\d\d):(\d\d)(?:\.\d+)?(Z|[+-]\d\d:?\d\d)?$', s or "")
    if not m: return ""
    y, mo, d, h, mi, se = map(int, m.groups()[:6])
    dt = datetime.datetime(y, mo, d, h, mi, se)
    tz = m.group(7)
    if tz and tz != "Z":
        sign = 1 if tz[0] == "+" else -1
        t = tz[1:].replace(":", "")
        dt -= sign * datetime.timedelta(hours=int(t[:2]), minutes=int(t[2:]))
    return dt.strftime("%Y-%m-%dT%H:%M:%SZ")
# Page suivante : on ne garde que le chemin et la requête (l'hôte du lien est ignoré, les identifiants
# ne partent ainsi que vers le canal OpenHIM). « ! » = lien inattendu.
nxt = ""
for l in b.get("link", []):
    if l.get("relation") == "next":
        u = urllib.parse.urlsplit(l.get("url", ""))
        nxt = u.path + ("?" + u.query if u.query else "")
        if not nxt.startswith("/openmrs/") or any(c.isspace() for c in nxt): nxt = "!"
mx = ""
for e in b.get("entry", []):
    r = e.get("resource", {})
    if r.get("resourceType") != "Patient": continue
    lu = norm(r.get("meta", {}).get("lastUpdated"))
    mx = max(mx, lu)
    print("P\t%s\t%s" % (r.get("id", ""), lu))
print("M\t%s" % mx)
print("N\t%s" % nxt)
PY
}
py_build_body() { python3 -I - "$1" "$2" "$3" <<'PY'
import json, sys
b = json.load(open(sys.argv[1])); u = sys.argv[2]
for e in b.get("entry", []):
    r = e.get("resource", {})
    if r.get("id") == u:
        for k in ("id", "meta", "text"): r.pop(k, None)
        r.setdefault("identifier", []).append({"system": "urn:openmrs:patient-uuid", "value": u})
        json.dump(r, open(sys.argv[3], "w"))
        sys.exit(0)
sys.exit(1)
PY
}
py_patient_id() { python3 -I - "$1" <<'PY'
import json, sys
try: d = json.load(open(sys.argv[1]))
except Exception: sys.exit(0)
if d.get("resourceType") == "Patient": print(d.get("id", ""))
elif d.get("resourceType") == "Bundle":
    for e in d.get("entry", []):
        r = e.get("resource", {})
        if r.get("resourceType") == "Patient": print(r.get("id", "")); break
PY
}
py_identifier_body() { python3 -I - "$1" "$2" "$3" <<'PY'
import json, sys
print(json.dumps({"identifier": sys.argv[3], "identifierType": sys.argv[1], "location": sys.argv[2], "preferred": False}))
PY
}

# --- État : map.tsv = uuid <TAB> idHAPI <TAB> identifiant écrit dans OpenMRS (0/1) ---
map_get() { awk -F'\t' -v u="$1" '$1==u {print $2 "\t" $3; exit}' "$MAP"; }
map_set() {
  awk -F'\t' -v u="$1" '$1!=u' "$MAP" > "$MAP.new"
  printf '%s\t%s\t%s\n' "$1" "$2" "$3" >> "$MAP.new"
  mv "$MAP.new" "$MAP"
}

# Id HAPI : corps (201/200) -> en-tête Location -> recherche par identifiant (filet de sécurité)
hapi_id_from_response() {
  local id
  id="$(py_patient_id "$RESP")"
  if [[ -z "$id" ]]; then
    id="$(tr -d '\r' < "$HDR" | sed -n 's#^[Ll]ocation:.*/Patient/\([^/ ]*\).*#\1#p' | head -1)"
  fi
  printf '%s' "$id"
}

# --- Un cycle ---
SEEN=0; CREATED=0; SYNCED=0; WRITTEN=0; ERRORS=0
cycle() {
  SEEN=0; CREATED=0; SYNCED=0; WRITTEN=0; ERRORS=0
  local wm; wm="$(cat "$WMF")"

  local path="/openmrs/ws/fhir2/R4/Patient?_lastUpdated=ge${wm}&_count=100"
  local maxlu="" next="" pages=0 kind a b
  # Toutes les pages du résultat sont lues avant d'avancer le repère.
  while [[ -n "$path" ]]; do
    pages=$((pages+1))
    if [[ "$path" == "!" || "$pages" -gt 100 ]]; then log "ERREUR: pagination OpenMRS inattendue (page $pages)"; ERRORS=$((ERRORS+1)); return; fi
    req2 GET "$CHAN$path" -g -H 'Accept: application/fhir+json'
    if [[ "$CODE" != "200" ]]; then log "ERREUR: lecture OpenMRS via OpenHIM : HTTP $CODE (attendu 200)"; ERRORS=$((ERRORS+1)); return; fi
    cp "$RESP" "$BUNDLE"
    py_parse_bundle "$BUNDLE" > "$LIST" || { log "ERREUR: réponse OpenMRS illisible (pas du JSON FHIR)"; ERRORS=$((ERRORS+1)); return; }

    next=""
    while IFS=$'\t' read -r kind a b; do
      case "$kind" in
        M) if [[ "$a" > "$maxlu" ]]; then maxlu="$a"; fi ;;
        N) next="$a" ;;
        P) process_patient "$a" ;;
      esac
    done < "$LIST"
    path="$next"
  done

  if [[ "$SERVICE" == "0" || $((CREATED+WRITTEN+ERRORS)) -gt 0 ]]; then
    log "cycle: $SEEN patient(s) vu(s) depuis $wm | créés dans HAPI: $CREATED | déjà synchronisés: $SYNCED | identifiants écrits dans OpenMRS: $WRITTEN | erreurs: $ERRORS$([[ $DRY == 1 ]] && echo ' (dry-run : rien écrit)')"
  fi

  if [[ "$DRY" == "0" && "$ERRORS" == "0" ]]; then
    if [[ -n "$maxlu" ]]; then echo "$maxlu" > "$WMF"; fi
    touch "$STATE/last-ok"
  fi
}

process_patient() {
  local uuid="$1" known hapi wb
  if ! [[ "$uuid" =~ $UUID_RE ]]; then log "ERREUR: identifiant de patient inattendu, ignoré"; ERRORS=$((ERRORS+1)); return; fi
  SEEN=$((SEEN+1))
  known="$(map_get "$uuid")"
  hapi=""; wb=0
  if [[ -n "$known" ]]; then hapi="${known%%$'\t'*}"; wb="${known##*$'\t'}"; fi

  if [[ -z "$hapi" ]]; then
    if [[ "$DRY" == "1" ]]; then log "dry-run: patient $uuid serait créé dans HAPI via OpenHIM"; CREATED=$((CREATED+1)); return; fi
    py_build_body "$BUNDLE" "$uuid" "$BODY" || { log "ERREUR: patient $uuid introuvable dans la réponse"; ERRORS=$((ERRORS+1)); return; }
    req2 POST "$CHAN/fhir/Patient" -H 'Content-Type: application/fhir+json' -H 'Accept: application/fhir+json' \
      -H "If-None-Exist: identifier=urn:openmrs:patient-uuid|$uuid" --data-binary "@$BODY"
    case "$CODE" in
      200|201)
        hapi="$(hapi_id_from_response)"
        if [[ -z "$hapi" ]]; then
          req2 GET "$CHAN/fhir/Patient?identifier=urn:openmrs:patient-uuid%7C$uuid&_elements=id" -H 'Accept: application/fhir+json'
          [[ "$CODE" == "200" ]] && hapi="$(py_patient_id "$RESP")"
        fi
        if [[ -z "$hapi" ]]; then log "ERREUR: HAPI a répondu $CODE mais aucun id lu pour $uuid"; ERRORS=$((ERRORS+1)); return; fi
        map_set "$uuid" "$hapi" 0
        CREATED=$((CREATED+1)); log "patient $uuid -> HAPI Patient/$hapi (HTTP $CODE)"
        ;;
      *) log "ERREUR: POST /fhir/Patient pour $uuid : HTTP $CODE"; ERRORS=$((ERRORS+1)); return ;;
    esac
  else
    SYNCED=$((SYNCED+1))
  fi

  if [[ "$WRITEBACK" == "1" && "$wb" != "1" && "$DRY" == "0" ]]; then
    py_identifier_body "$TYPE_UUID" "$LOC_UUID" "$hapi" > "$BODY"
    req2 POST "$CHAN/openmrs/ws/rest/v1/patient/$uuid/identifier" -H 'Content-Type: application/json' --data-binary "@$BODY"
    case "$CODE" in
      200|201) map_set "$uuid" "$hapi" 1; WRITTEN=$((WRITTEN+1)); log "identifiant HAPI $hapi écrit dans OpenMRS pour $uuid (HTTP $CODE)" ;;
      *) log "ERREUR: écriture de l'identifiant dans OpenMRS pour $uuid : HTTP $CODE"; ERRORS=$((ERRORS+1)) ;;
    esac
  fi
}

# --- Démarrage ---
if [[ "$DRY" == "1" ]]; then
  # dry-run : le repère vit dans le dossier temporaire, l'état réel n'est pas modifié
  REAL_WMF="$WMF"; WMF="$TMP/watermark"
  if [[ -n "$SINCE" ]]; then echo "$SINCE" > "$WMF"
  elif [[ -s "$REAL_WMF" ]]; then cp "$REAL_WMF" "$WMF"
  else now_utc > "$WMF"; fi
else
  if [[ -n "$SINCE" ]]; then echo "$SINCE" > "$WMF"
  elif [[ ! -s "$WMF" ]]; then now_utc > "$WMF"; fi
fi

log "relais démarré : canal $CHAN, client $CLIENT_ID, écriture de l'id dans OpenMRS: $([[ $WRITEBACK == 1 ]] && echo oui || echo 'non (RELAY_IDENTIFIER_TYPE_UUID / RELAY_LOCATION_UUID absents)'), mode: $([[ $DRY == 1 ]] && echo dry-run || echo réel)"
# Un témoin laissé par un démarrage précédent ne doit pas faire paraître le service sain.
[[ "$DRY" == "1" ]] || rm -f "$STATE/last-ok"
while true; do
  cycle
  if [[ "$ERRORS" != "0" && "$SERVICE" == "0" ]]; then log "arrêt : erreur (les erreurs serveur ont été rejouées une fois). Voir les messages ci-dessus."; exit 1; fi
  [[ "$ONCE" == "1" ]] && break
  sleep "$INTERVAL"
done
