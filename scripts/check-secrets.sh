#!/usr/bin/env bash
# Vérifie qu'aucune valeur secrète de .env n'apparaît dans les fichiers suivis par Git
# (en clair, ou cachée dans une chaîne base64 type « Authorization: Basic ... »).
# Option --history : cherche aussi dans tous les commits (git log -S).
# N'affiche que des NOMS de variables et de fichiers, jamais de valeurs.
# Code retour : 0 = rien trouvé, 1 = secret trouvé, 2 = .env absent.
set -uo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
[[ -f .env ]] || { echo "ERREUR: .env introuvable" >&2; exit 2; }

HISTORY=0; [[ "${1:-}" == "--history" ]] && HISTORY=1
found=0

# Fichiers texte suivis + fichiers de l'index (ajoutés mais pas encore commités)
FILES=()   # compatible bash 3.2 (macOS) : pas de mapfile
while IFS= read -r f; do FILES+=("$f"); done < <({ git ls-files; git diff --cached --name-only --diff-filter=AM; } | sort -u)

while IFS= read -r line; do
  [[ "$line" =~ ^[[:space:]]*# || "$line" != *=* ]] && continue
  key="${line%%=*}"; val="${line#*=}"
  val="${val%\"}"; val="${val#\"}"; val="${val%\'}"; val="${val#\'}"
  [[ "$key" =~ (PASSWORD|TOKEN|SECRET|KEY) ]] || continue
  [[ ${#val} -ge 6 ]] || continue                      # trop court = faux positifs

  for f in "${FILES[@]}"; do
    [[ -f "$f" ]] || continue
    if grep -qIF -- "$val" "$f" 2>/dev/null; then
      echo "TROUVÉ (clair)  : $key dans $f"; found=1; continue
    fi
    # chaînes base64 décodées : « Basic dXNlcjpwYXNz », jetons encodés, etc.
    while IFS= read -r tok; do
      dec="$(printf '%s' "$tok" | base64 -d 2>/dev/null || true)"
      if [[ -n "$dec" && "$dec" == *"$val"* ]]; then
        echo "TROUVÉ (base64) : $key dans $f"; found=1; break
      fi
    done < <(grep -oIE '[A-Za-z0-9+/]{12,}={0,2}' "$f" 2>/dev/null | sort -u)
  done

  if [[ $HISTORY -eq 1 ]]; then
    b64="$(printf '%s' "$val" | base64 | tr -d '\n')"
    n=$(git log --all --oneline -S"$val" 2>/dev/null | wc -l | tr -d ' ')
    [[ "$n" -gt 0 ]] && { echo "HISTORIQUE      : $key présent (clair) dans $n commit(s) : $(git log --all --format=%h -S"$val" | paste -sd' ' -)"; found=1; }
    # base64 de « user:valeur » : on teste l'alignement du motif en cherchant la valeur encodée seule
    n=$(git log --all --oneline -S"${b64:0:12}" 2>/dev/null | wc -l | tr -d ' ')
    [[ "$n" -gt 0 && ${#val} -ge 12 ]] && echo "  (indice base64 seul, à vérifier : $key, $n commit(s))"
  fi
done < .env

if [[ $found -eq 0 ]]; then echo "OK : aucune valeur secrète de .env trouvée dans les fichiers suivis."; exit 0
else echo "ECHEC : des secrets sont exposés (voir ci-dessus). Ne pas commiter / à faire tourner." >&2; exit 1; fi
