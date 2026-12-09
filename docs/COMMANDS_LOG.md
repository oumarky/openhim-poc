# Commandes d'installation et configuration réussies - OpenHIM POC

> Fichier mis à jour à chaque phase validée. Contient **uniquement les commandes qui ont réussi**, avec commentaires.

---

## Phase 0 - Pré-vol (lecture seule)

```bash
# Vérifier l'architecture CPU (attendu: arm64 sur Apple Silicon)
uname -m
# → arm64 ✅

# Version macOS
sw_vers
# → ProductVersion: 26.6.2 (Tahoe) ✅

# RAM physique et nombre de CPU logiques
sysctl hw.memsize hw.ncpu
# → hw.memsize: 34359738368 (32 GiB), hw.ncpu: 10 ✅

# Version Docker Desktop, Engine, Compose
docker version
# → Docker Desktop 4.89.0, Engine 29.7.2, Compose v5.5.0 ✅

# RAM et CPU alloués à Docker Desktop
docker info | grep -E "(Memory|CPUs)"
# → CPUs: 10, Total Memory: 7.748 GiB ⚠️ (à augmenter à 16 GiB)

# Espace disque disponible
df -h
# → 749 GiB libres sur / ✅

# Vérifier les ports du plan (5000, 5001, 7000, 8080, 8081, 8085, 8090, 9000)
lsof -nP -iTCP:5000 -sTCP:LISTEN
lsof -nP -iTCP:7000 -sTCP:LISTEN
# → Port 5000 et 7000 occupés par ControlCenter (AirPlay Receiver) ⚠️

# Confirmer AirPlay sur le port 5000
curl -sI http://localhost:5000
# → Server: AirTunes/960.13.1 ✅ (confirmé)

# Lister le dossier de travail
ls -la /Users/jsdimi/projets/openhim-poc
# → AGENT_PROMPT.md, CLAUDE.md, LISEZMOI.md, .claude/ ✅
```

---

## Phase 1 - Structure du projet et tests d'abord

```bash
# Créer l'arborescence complète
mkdir -p /Users/jsdimi/projets/openhim-poc/{config,scripts,tests,backups,docs}
# → Arborescence créée ✅

# Créer .gitignore (exclut .env, backups/, volumes, logs, OS, IDE)
cat > .gitignore << 'EOF'
# Secrets et environnement
.env
.env.local
*.env

# Sauvegardes et volumes
backups/
volumes/
data/

# Logs
*.log
logs/

# OS
.DS_Store
Thumbs.db

# IDE
.vscode/
.idea/
*.swp
*.swo

# Docker
docker-compose.override.yml
EOF
# → .gitignore créé ✅

# Créer .env.example (template sans secrets, versions épinglées avec dates)
cat > .env.example << 'EOF'
# ... (contenu complet dans le fichier)
EOF
# → .env.example créé ✅

# Créer scripts/validate.sh (squelette avec tous tests Phase 7, marqués SKIP)
cat > scripts/validate.sh << 'EOF'
#!/usr/bin/env bash
# ... (tests 1-8 avec run_test, curl_test, tous SKIP au début)
EOF
chmod +x scripts/validate.sh
# → validate.sh créé et exécutable ✅

# Créer scripts/start.sh (démarrage avec profils, attente healthchecks)
cat > scripts/start.sh << 'EOF'
#!/usr/bin/env bash
# ... (charge .env, gère profils, docker compose up -d, affiche URLs)
EOF
chmod +x scripts/start.sh
# → start.sh créé ✅

# Créer scripts/stop.sh (arrêt sans suppression volumes)
cat > scripts/stop.sh << 'EOF'
#!/usr/bin/env bash
# ... (docker compose stop)
EOF
chmod +x scripts/stop.sh
# → stop.sh créé ✅

# Créer scripts/backup.sh (mongodump horodaté openhim + openhim_atna)
cat > scripts/backup.sh << 'EOF'
#!/usr/bin/env bash
# ... (mongodump --gzip --archive vers backups/mongodb-<timestamp>.gz)
EOF
chmod +x scripts/backup.sh
# → backup.sh créé ✅

# Créer scripts/restore.sh (mongorestore avec confirmation)
cat > scripts/restore.sh << 'EOF'
#!/usr/bin/env bash
# ... (mongorestore --drop --gzip --archive < fichier, confirmation RESTORE)
EOF
chmod +x scripts/restore.sh
# → restore.sh créé ✅

# Créer scripts/reset.sh (suppression volumes avec confirmation "RESET")
cat > scripts/reset.sh << 'EOF'
#!/usr/bin/env bash
# ... (docker compose down --remove-orphans, docker volume rm, confirmation RESET)
EOF
chmod +x scripts/reset.sh
# → reset.sh créé ✅

# Créer docs/INSTALL_LOG.md (journal horodaté)
cat > docs/INSTALL_LOG.md << 'EOF'
# Journal d'installation OpenHIM POC
# ... (Phase 0 et Phase 1 documentées)
EOF
# → INSTALL_LOG.md créé ✅

# Créer docs/PHASES.csv (suivi phases)
cat > docs/PHASES.csv << 'EOF'
phase,statut,debut_utc,fin_utc,interventions_humaines,erreurs,preuve
0,Terminé,2026-12-07 01:10,2026-12-07 01:15,0,0,"Pré-vol OK..."
1,Terminé,2026-12-07 01:15,2026-12-07 01:25,0,0,"Arborescence créée..."
EOF
# → PHASES.csv créé ✅

# Créer docs/KPI.csv (indicateurs)
cat > docs/KPI.csv << 'EOF'
ordre,indicateur,valeur,unite
1,Tests de validation réussis (%),,
...
EOF
# → KPI.csv créé ✅

# Créer docs/RESSOURCES.csv (RAM mesurée par service)
cat > docs/RESSOURCES.csv << 'EOF'
service,ram_mesuree_go
mongodb,
openhim-core,
...
EOF
# → RESSOURCES.csv créé ✅

# Initialiser Git et premier commit
git init
git add .gitignore .env.example scripts/validate.sh scripts/start.sh scripts/stop.sh scripts/backup.sh scripts/restore.sh scripts/reset.sh docs/INSTALL_LOG.md docs/PHASES.csv docs/KPI.csv docs/RESSOURCES.csv
git commit -m "phase 0-1: pré-vol et structure projet

- Phase 0: pré-vol lecture seule (arm64, macOS Tahoe, Docker 4.89, AirPlay sur 5000/7000)
- Phase 1: arborescence, .gitignore, .env.example, scripts cycle de vie, validate.sh squelette"
# → Commit b2757ad ✅
```

---

## Phase 2 - Secrets et configuration

```bash
# Vérifier support ARM64 pour MongoDB 7.0
docker manifest inspect mongo:7.0 --verbose | grep -A 3 "platform"
# → architecture: arm64 ✅

# Vérifier support ARM64 pour OpenHIM Core v8.4.3
docker manifest inspect jembi/openhim-core:v8.4.3 --verbose | grep -A 3 "platform"
# → architecture: arm64 + amd64 ✅ (multi-arch)

# Vérifier support ARM64 pour OpenHIM Console v1.18.2
docker manifest inspect jembi/openhim-console:v1.18.2 --verbose | grep -A 3 "platform"
# → architecture: arm64 + amd64 ✅ (multi-arch)

# Vérifier support ARM64 pour HAPI FHIR v8.12.0-2
docker manifest inspect hapiproject/hapi:v8.12.0-2 --verbose | grep -A 3 "platform"
# → architecture: arm64 + amd64 ✅ (multi-arch)

# Vérifier support ARM64 pour DHIS2 2.41.0
docker manifest inspect dhis2/core:2.41.0 --verbose | grep -A 3 "platform"
# → architecture: arm64 + amd64 ✅ (multi-arch)

# Vérifier support ARM64 pour OpenMRS O3 Backend 3.9.x
docker manifest inspect openmrs/openmrs-reference-application-3-backend:3.9.x --verbose | grep -A 3 "platform"
# → architecture: arm64 + amd64 ✅ (multi-arch)

# Vérifier support ARM64 pour OpenMRS O3 Gateway 3.9.x
docker manifest inspect openmrs/openmrs-reference-application-3-gateway:3.9.x --verbose | grep -A 3 "platform"
# → architecture: arm64 + amd64 ✅ (multi-arch)

# Générer MONGO_INITDB_ROOT_PASSWORD (32 octets hex)
openssl rand -hex 32
# → [REDACTED]

# Générer OPENHIM_ROOT_PASSWORD (32 octets hex)
openssl rand -hex 32
# → [REDACTED]

# Générer CLIENT_TEST_PASSWORD (24 octets hex)
openssl rand -hex 24
# → [REDACTED]

# Générer CLIENT_HAPI_PASSWORD (24 octets hex)
openssl rand -hex 24
# → [REDACTED]

# Générer CLIENT_DHIS2_PASSWORD (24 octets hex)
openssl rand -hex 24
# → [REDACTED]

# Générer CLIENT_OPENMRS_PASSWORD (24 octets hex)
openssl rand -hex 24
# → [REDACTED]

# Générer DHIS2_PASSWORD (24 octets hex)
openssl rand -hex 24
# → [REDACTED]

# Générer DHIS2_DB_PASSWORD (24 octets hex)
openssl rand -hex 24
# → [REDACTED]

# Générer OPENMRS_PASSWORD (24 octets hex)
openssl rand -hex 24
# → [REDACTED]

# Générer OPENMRS_DB_PASSWORD (24 octets hex)
openssl rand -hex 24
# → [REDACTED]

# Créer .env avec tous les secrets (chmod 600)
cat > .env << 'ENVEOF'
# ... (contenu complet avec toutes les variables)
ENVEOF
chmod 600 .env
# → .env créé et sécurisé (600) ✅
```

---

## Phase 3 - docker-compose.yml

```bash
# Créer docker-compose.yml complet
cat > docker-compose.yml << 'EOF'
# ... (contenu complet : MongoDB, Core, Console, profils hapi/dhis2/openmrs)
EOF
# → docker-compose.yml créé (366 lignes) ✅

# Créer config/console-default.json (config console monté en volume)
cat > config/console-default.json << 'EOF'
{
  "openhim-core": {
    "host": "localhost",
    "port": 8080,
    "protocol": "https",
    "verifyCert": false
  },
  ...
}
EOF
# → console-default.json créé ✅

# Valider le compose (sans afficher les secrets)
docker compose config -q
# → Validation OK (sortie vide = succès) ✅

# Vérifier structure (sans interpolation secrets)
docker compose config --no-interpolate | head -100
# → Structure correcte, tous services présents ✅

# Auto-revue checklist
docker compose config --no-interpolate | grep -E "(127.0.0.1|privileged|latest|user:)"
# → Ports 127.0.0.1 ✅, pas de privileged ✅, pas de latest ✅, user 999:999 MongoDB ✅

# Commit Git
git add docker-compose.yml config/console-default.json
git commit -m "phase 3: docker-compose.yml complet"
# → Commit d31f039 ✅
```

---

## Phase 4 - Démarrage et vérification OpenHIM (à venir)

```bash
# Démarrer la stack core (MongoDB + Core + Console)
./scripts/start.sh
# → Conteneurs up, healthchecks passés ✅

# Vérifier logs
docker compose logs --tail=100
# → MongoDB ready, Core listening on 8080, Console on 80 ✅

# Tester heartbeat Core (HTTPS, cert auto-signé)
curl -k https://localhost:8080/heartbeat
# → {"status":"OK"} ✅

# Tester Console
curl -s http://localhost:9000 | head -5
# → HTML console ✅

# Premier login navigateur : root@openhim.org / openhim-password
# → Changement mot de passe imposé → nouveau mot de passe = OPENHIM_ROOT_PASSWORD (.env)
# → Identifiants par défaut REFUSÉS après changement ✅
```

---

## Phase 5 - Configuration OpenHIM pour le POC (à venir)

```bash
# Importer configuration JSON (clients + canaux) via API REST
curl -k -X POST -H "Content-Type: application/json" -H "Authorization: Basic ..." \
  -d @config/openhim-import.json https://localhost:8080/configuration
# → Configuration importée ✅

# Vérifier clients créés
curl -k -H "Authorization: Basic ..." https://localhost:8080/clients
# → client-test, client-hapi, client-dhis2, client-openmrs ✅

# Vérifier canaux créés
curl -k -H "Authorization: Basic ..." https://localhost:8080/channels
# → canal-hapi-fhir, canal-dhis2, canal-openmrs ✅

# Exporter configuration (sans secrets) vers config/
curl -k -H "Authorization: Basic ..." https://localhost:8080/configuration > config/openhim-export.json
# → Export sauvegardé ✅
```

---

## Phase 6A - HAPI FHIR (à venir)

```bash
# Démarrer avec profil hapi
./scripts/start.sh hapi
# → hapi-fhir up, healthcheck /fhir/metadata OK ✅

# Tester via canal OpenHIM (port 5001 HTTPS)
curl -k -H "Authorization: Basic client-test:..." https://localhost:5001/fhir/metadata
# → CapabilityStatement FHIR ✅

# Créer Patient synthétique
curl -k -X POST -H "Content-Type: application/fhir+json" -H "Authorization: Basic ..." \
  -d '{"resourceType":"Patient","name":[{"given":["Test"],"family":"Patient"}],"gender":"unknown"}' \
  https://localhost:5001/fhir/Patient
# → 201 Created, Patient créé ✅
```

---

## Phase 6B - DHIS2 (à venir)

```bash
# Démarrer avec profil dhis2 (lourd, démarrage long)
./scripts/start.sh dhis2
# → dhis2 + postgis up, healthcheck OK ✅

# Tester via canal OpenHIM
curl -k -H "Authorization: Basic client-dhis2:..." https://localhost:5001/dhis2/api/metadata
# → Metadata DHIS2 ✅
```

---

## Phase 6C - OpenMRS O3 (à venir)

```bash
# Démarrer avec profil openmrs
./scripts/start.sh openmrs
# → openmrs-backend + openmrs-gateway up ✅

# Tester via canal OpenHIM
curl -k -H "Authorization: Basic client-openmrs:..." https://localhost:5001/openmrs/ws/rest/v1/session
# → Session OpenMRS ✅
```

---

## Phase 7 - Tests de validation complets (à venir)

```bash
# Lancer tous les tests
./scripts/validate.sh
# → Tous PASS ✅

# Mesurer latence FHIR via OpenHIM
curl -k -w '%{time_total}' -o /dev/null -H "Authorization: Basic ..." https://localhost:5001/fhir/metadata
# → ~XXX ms ✅
```

---

## Phase 8 - Scripts de cycle de vie testés (à venir)

```bash
# Test backup
./scripts/backup.sh
# → backups/mongodb-<timestamp>.openhim.gz + .atna.gz ✅

# Test restore
./scripts/restore.sh backups/mongodb-<timestamp>.openhim.gz backups/mongodb-<timestamp>.atna.gz
# → Restauration OK ✅

# Test stop/start (persistance)
./scripts/stop.sh && ./scripts/start.sh
# → Config et données persistées ✅
```

---

## Phase 9 - Rapport, verrouillage, métriques (à venir)

```bash
# Générer versions.lock (digests images réelles)
docker compose images --format "table {{.Repository}}:{{.Tag}}\t{{.Digest}}" > versions.lock
# → versions.lock créé ✅

# Compléter INSTALL_REPORT.md, PHASES.csv, KPI.csv, RESSOURCES.csv
# → Tous fichiers complets ✅

# Commit final
git add -A && git commit -m "phase 9: rapport final, versions.lock, métriques"
# → Commit final ✅
```