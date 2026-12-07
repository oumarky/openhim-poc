# Journal d'installation OpenHIM POC

Format : horodatage UTC ISO (`date -u +%Y-%m-%dT%H:%M:%SZ`), phase, commande, but, résultat.

---

## 2026-12-07T01:10:00Z — Phase 0 : Pré-vol (lecture seule)

**Commandes** :
- `uname -m` → `arm64` ✅
- `sw_vers` → macOS Tahoe 26.6.2 ✅
- `sysctl hw.memsize hw.ncpu` → 32 GiB, 10 CPU ✅
- `docker version` → Docker Desktop 4.89.0, Engine 29.7.2, Compose v5.5.0 ✅
- `docker info` → RAM Docker 7.75 GiB, CPU 10 ⚠️ (à augmenter à 16 GiB)
- `df -h` → 749 GiB libres ✅
- `lsof -nP -iTCP:<ports>` → Port 5000 et 7000 occupés par AirPlay Receiver (ControlCenter)
- `curl -sI http://localhost:5000` → `Server: AirTunes/960.13.1` confirmé

**Résultat** : Pré-vol OK, compatibilité ARM64 à vérifier par image, port 5000 remappé sur 15000.

---

## 2026-12-07T01:15:00Z — Phase 1 : Structure du projet et tests d'abord

**Commandes** :
- `mkdir -p config scripts tests backups docs` ✅
- Création `.gitignore` (exclut .env, backups/, volumes) ✅
- Création `.env.example` (variables sans secrets, versions épinglées) ✅
- Création `scripts/validate.sh` (squelette avec tous tests Phase 7, marqués SKIP) ✅
- Création `scripts/start.sh` (démarrage avec profils, attente healthchecks) ✅
- Création `scripts/stop.sh` (arrêt sans suppression volumes) ✅
- Création `scripts/backup.sh` (mongodump horodaté openhim + openhim_atna) ✅
- Création `scripts/restore.sh` (mongorestore avec confirmation) ✅
- Création `scripts/reset.sh` (suppression volumes avec confirmation "RESET") ✅
- `chmod +x scripts/*.sh` ✅

**Résultat** : Arborescence complète, scripts de cycle de vie prêts, validation squelette en place.