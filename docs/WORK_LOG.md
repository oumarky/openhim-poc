# Journal de travail pas-à-pas - OpenHIM POC

> Fichier mis à jour en continu. Décrit **ce qui a été fait**, **pourquoi**, **les décisions**, **les problèmes rencontrés**.

---

## 2026-12-07 01:10 UTC - Phase 0 : Pré-vol (lecture seule)

### Actions effectuées
1. **Vérification architecture** : `uname -m` → `arm64` (Apple M2 Pro). Conforme.
2. **Version macOS** : `sw_vers` → Tahoe 26.6.2 (25G83). Non testé officiellement mais base Darwin 25.x.
3. **Ressources physiques** : `sysctl hw.memsize hw.ncpu` → 32 GiB RAM, 10 CPU logiques. Excellent pour POC.
4. **Docker Desktop** : `docker version` → 4.89.0, Engine 29.7.2, Compose v5.5.0. À jour.
5. **Ressources Docker** : `docker info` → **7.75 GiB RAM allouée, 10 CPU**. ⚠️ **Insuffisant** pour stack complète (OpenHIM + MongoDB + HAPI + DHIS2 + OpenMRS ≈ 12-14 GiB). **Action requise** : augmenter à 16 GiB / 8 CPU dans Docker Desktop → Settings → Resources → Apply & Restart.
6. **Espace disque** : `df -h` → 749 GiB libres. OK.
7. **Ports occupés** : `lsof` sur tous les ports du plan.
   - **5000** : `ControlCenter` (AirPlay Receiver) - **CONFIRMÉ**
   - **7000** : `ControlCenter` (AirPlay Receiver) - **CONFIRMÉ**
   - 5001, 8080, 8081, 8085, 8090, 9000 : **LIBRES**
8. **Confirmation AirPlay** : `curl -sI http://localhost:5000` → `Server: AirTunes/960.13.1`. Port 5000 définitivement pris.

### Décisions prises
- **Port 5000 (canal HTTP OpenHIM)** → remappé sur **15000** (hôte) pour éviter conflit AirPlay. Ne pas désactiver AirPlay (action utilisateur sensible).
- **Port 7000** : non utilisé par notre plan, noté pour info.
- **RAM Docker** : demander augmentation à 16 GiB avant Phase 3.

### Problèmes identifiés
- RAM Docker trop faible (7.75 GiB) → doit être corrigé par l'utilisateur avant `docker compose up`.
- AirPlay sur 5000/7000 → géré par remappage.

---

## 2026-12-07 01:15 UTC - Phase 1 : Structure du projet et tests d'abord

### Actions effectuées
1. **Arborescence** : `mkdir -p config scripts tests backups docs` → créée.
2. **`.gitignore`** : exclut `.env`, `backups/`, `volumes/`, logs, OS, IDE, `docker-compose.override.yml`.
3. **`.env.example`** : template complet avec :
   - Variables projet (`COMPOSE_PROJECT_NAME`)
   - Versions épinglées avec dates de vérification ARM64 (à remplir)
   - Tous les ports hôtes sur `127.0.0.1`
   - MongoDB, OpenHIM Core, Console, Clients, HAPI, DHIS2, OpenMRS
   - **Pas de secrets** (commentaires indiquant `openssl rand`)
4. **`scripts/validate.sh`** : squelette complet avec :
   - Fonctions `run_test()` et `curl_test()` pour affichage PASS/FAIL/SKIP
   - 8 groupes de tests (infra, core API, console, canal FHIR, auth invalide, persistance, systèmes connectés, mesures)
   - Tous marqués `SKIP` avec raison (phase non atteinte)
   - Compteurs et résumé final
5. **`scripts/start.sh`** : démarrage avec profils Compose, charge `.env`, attend healthchecks, affiche URLs.
6. **`scripts/stop.sh`** : arrêt simple (`docker compose stop`), conserve volumes.
7. **`scripts/backup.sh`** : `mongodump --gzip --archive` pour `openhim` + `openhim_atna`, horodaté UTC.
8. **`scripts/restore.sh`** : `mongorestore --drop --gzip --archive`, confirmation interactive `RESTORE`.
9. **`scripts/reset.sh`** : **destructif** - `docker compose down --remove-orphans` + `docker volume rm`, confirmation interactive `RESET`.
10. **`docs/INSTALL_LOG.md`** : journal horodaté ISO UTC (Phase 0 + 1).
11. **`docs/PHASES.csv`** : suivi phases (statut, dates, interventions, erreurs, preuve).
12. **`docs/KPI.csv`** : 14 indicateurs dans l'ordre imposé.
13. **`docs/RESSOURCES.csv`** : RAM mesurée par service (vide pour l'instant).
14. **Git init + commit** : `git init`, add fichiers Phase 0-1, commit `b2757ad` "phase 0-1: pré-vol et structure projet".

### Décisions prises
- **Versions dans `.env.example`** : mises à jour plus tard après vérification ARM64 (Phase 2).
- **Scripts en bash strict** : `set -euo pipefail`, idempotents, commentés.
- **Profils Compose** : `hapi`, `dhis2`, `openmrs` pour contrôler la RAM.
- **Ports** : tous sur `127.0.0.1:` dans les scripts (détail dans compose Phase 3).

### Problèmes identifiés
- Aucun bloquant. Structure prête.

---

## 2026-12-07 01:25 UTC - Phase 2 : Secrets et configuration (vérifications ARM64 + génération secrets)

### Actions effectuées
1. **Vérification ARM64 pour chaque image** via `docker manifest inspect --verbose` :

| Image | Tag | ARM64 | AMD64 | Statut |
|---|---|---|---|---|
| `mongo` | `7.0` | ✅ | ✅ | OK |
| `jembi/openhim-core` | `v8.4.3` | ✅ | ✅ | **Multi-arch** ✅ |
| `jembi/openhim-console` | `v1.18.2` | ✅ | ✅ | **Multi-arch** ✅ |
| `hapiproject/hapi` | `v8.12.0-2` | ✅ | ✅ | **Multi-arch** ✅ |
| `dhis2/core` | `2.41.0` | ✅ | ✅ | **Multi-arch** ✅ |
| `openmrs/openmrs-reference-application-3-backend` | `3.9.x` | ✅ | ✅ | **Multi-arch** ✅ |
| `openmrs/openmrs-reference-application-3-gateway` | `3.9.x` | ✅ | ✅ | **Multi-arch** ✅ |

   **Toutes les images sont multi-arch (ARM64 natif)**. Pas d'émulation Rosetta nécessaire. ✅

2. **Choix des versions finales** (stables, ARM64 natif) :
   - MongoDB : `7.0` (LTS, compatible OpenHIM récent)
   - OpenHIM Core : `v8.4.3` (stable, multi-arch, pas `v8.5.1` qui est amd64-only)
   - OpenHIM Console : `v1.18.2` (stable, multi-arch, pas `v2.x` qui sont alpha)
   - HAPI FHIR : `v8.12.0-2` (stable, multi-arch, tomcat)
   - DHIS2 : `2.41.0` (stable, `dhis2/core` pas `core-dev`)
   - OpenMRS O3 : `3.9.x` (stable, backend + gateway multi-arch)

3. **Génération de 12 secrets** via `openssl rand -hex` (hex = pas de caractères spéciaux shell) :
   - `MONGO_INITDB_ROOT_PASSWORD` (32 octets)
   - `OPENHIM_ROOT_PASSWORD` (32 octets) - pour le compte `root@openhim.org` après premier login
   - `CLIENT_TEST_PASSWORD` (24 octets) - client de test générique
   - `CLIENT_HAPI_PASSWORD` (24 octets) - client canal HAPI
   - `CLIENT_DHIS2_PASSWORD` (24 octets) - client canal DHIS2
   - `CLIENT_OPENMRS_PASSWORD` (24 octets) - client canal OpenMRS
   - `DHIS2_PASSWORD` (24 octets) - admin DHIS2
   - `DHIS2_DB_PASSWORD` (24 octets) - PostgreSQL DHIS2
   - `OPENMRS_PASSWORD` (24 octets) - admin OpenMRS
   - `OPENMRS_DB_PASSWORD` (24 octets) - MySQL OpenMRS

4. **Création `.env`** avec toutes les variables (versions, ports, secrets) + `chmod 600`.

### Décisions prises
- **`openssl rand -hex`** au lieu de `-base64` : évite `/` `+` `=` problématiques dans les URLs de connexion MongoDB.
- **OpenHIM Core v8.4.3** et non `v8.5.1` : `v8.5.1` est **amd64-only** (vérifié via manifest). `v8.4.3` est multi-arch.
- **OpenHIM Console v1.18.2** et non `v2.x` : les `v2.x` sont `alpha` / `microfrontends` (instables).
- **HAPI FHIR `v8.12.0-2`** : tag `-2` = build 2 de la version 8.12.0, multi-arch confirmé.
- **DHIS2 `dhis2/core:2.41.0`** : image officielle stable, pas `core-dev` (rebuild quotidien).
- **OpenMRS `3.9.x`** : tag flottant stable (backend + gateway), multi-arch.

### Problèmes identifiés
- **RAM Docker toujours 7.75 GiB** : l'utilisateur doit redémarrer Docker Desktop après avoir changé le réglage à 16 GiB.
- **Docker Hub non connecté** : limite anonyme 100 pulls/6h. Suffisant pour ce POC (~10 images), mais Rosetta doit être activé au cas où.
- **Premier login OpenHIM** : sera fait par l'utilisateur dans le navigateur (compte `root@openhim.org` / `openhim-password` → changement imposé → nouveau mot de passe = `OPENHIM_ROOT_PASSWORD` du `.env`). L'agent ne saisit **jamais** de mot de passe.

### Fichiers créés/mis à jour
- `.env` (chmod 600, hors Git) ✅
- `docs/COMMANDS_LOG.md` (commandes réussies commentées) ✅
- `docs/WORK_LOG.md` (ce fichier) ✅

---

## 2026-12-07 01:40 UTC - Prochaine étape : Phase 3 - docker-compose.yml

### Plan Phase 3
1. Écrire `docker-compose.yml` avec :
   - Réseau `openhim-net`
   - MongoDB 7.0 : volume `mongodb-data`, healthcheck `mongosh ping`, utilisateur `admin`
   - OpenHIM Core v8.4.3 : `mongo_url`/`mongo_atnaUrl` vers service `mongodb`, `NODE_ENV=production`, `depends_on: mongodb:condition: service_healthy`, healthcheck `curl -k https://localhost:8080/heartbeat`, variables en **chaînes** (guillemets)
   - OpenHIM Console v1.18.2 : config via `default.json` monté depuis `config/` (variables `OPENHIM_CORE_MEDIATOR_HOSTNAME`/`OPENHIM_MEDIATOR_API_PORT` selon version)
   - Profils : `hapi`, `dhis2`, `openmrs`
   - Ports sur `127.0.0.1:` uniquement
   - Pas de `privileged`, pas de socket Docker, `restart: unless-stopped`
2. Valider avec `docker compose config -q`
3. Auto-revue (checklist : ports 127.0.0.1, pas de secrets en clair, versions épinglées, healthchecks, volumes, users non-root)
4. Commit Phase 3

### En attente de l'utilisateur
- [ ] **Augmenter RAM Docker à 16 GiB** (Settings → Resources → Apply & Restart)
- [ ] **Vérifier Rosetta activé** (Settings → General → "Use Rosetta for x86/amd64 emulation")
- [ ] Confirmer pour passer à la Phase 3

---

## 2026-12-07 01:45 UTC - Phase 3 : docker-compose.yml

### Actions effectuées
1. **Écriture `docker-compose.yml`** complet (366 lignes) avec :
   - Réseau dédié `openhim-net`
   - **MongoDB 7.0** : volume `mongodb-data` + `mongodb-config`, healthcheck `mongosh ping`, user `999:999` (non-root), limites 2G/1CPU
   - **OpenHIM Core v8.4.3** : variables d'env en **chaînes** (guillemets pour arrays JSON), `mongo_url`/`mongo_atnaUrl` vers service `mongodb`, `depends_on: mongodb:condition: service_healthy`, healthcheck `curl -k https://localhost:8080/heartbeat`, ports 8080/5000/5001 sur 127.0.0.1, limites 1G/0.5CPU
   - **OpenHIM Console v1.18.2** : config via `console-default.json` monté en volume read-only (host `localhost`, port 8080, HTTPS, `verifyCert: false`), variables `OPENHIM_CORE_MEDIATOR_HOSTNAME`/`OPENHIM_MEDIATOR_API_PORT`, port 9000 sur 127.0.0.1, limites 256M/0.25CPU
   - **Profil `hapi`** : HAPI FHIR v8.12.0-2, port 8090, healthcheck `/fhir/metadata`, limites 2G/1CPU
   - **Profil `dhis2`** : PostgreSQL/PostGIS 15-3.4 + DHIS2 core 2.41.0, ports 8085, healthchecks, limites DHIS2 6G/2CPU (lourd)
   - **Profil `openmrs`** : MySQL 8.0 + Backend 3.9.x + Gateway 3.9.x, port 8081, healthchecks, limites Backend 3G/1.5CPU
   - Tous les ports sur `127.0.0.1:` uniquement, pas de `privileged`, pas de socket Docker, `restart: unless-stopped`

2. **Création `config/console-default.json`** : configuration console pointant vers `localhost:8080` (API core accessible depuis navigateur), HTTPS avec `verifyCert: false` (certificat auto-signé)

3. **Validation** : `docker compose config -q` → **OK** (sortie vide = succès)

4. **Auto-revue checklist** via `docker compose config --no-interpolate` :
   - ✅ Tous ports sur `127.0.0.1:`
   - ✅ Aucun `privileged: true`
   - ✅ Aucune image `latest` (toutes versions épinglées via variables `.env`)
   - ✅ Healthchecks sur tous les services principaux
   - ✅ Volumes nommés pour persistance
   - ✅ User non-root MongoDB (999:999)
   - ✅ Limites ressources (deploy.resources.limits/reservations)

5. **Commit Git** : `d31f039` "phase 3: docker-compose.yml complet"

### Décisions prises
- **Variables en chaînes** : OpenHIM Core attend des chaînes pour les arrays JSON (ex: `api_authenticationTypes=["token", "basic", "local"]`) - piège connu des exemples obsolètes.
- **Console config via fichier** : plus robuste que variables d'env selon version ; `console-default.json` monté en read-only.
- **Port 5000 remappé** : hôte 15000 (AirPlay), conteneur 5000 inchangé.
- **Profils Compose** : permettent de démarrer seulement ce qu'on teste (RAM contrôlée).
- **Limites ressources** : évitent qu'un service (DHIS2 6G) ne sature la machine.

### Problèmes identifiés
- **DHIS2 très gourmand** : 6G RAM limite + 2G PostgreSQL = 8G. Avec OpenHIM + MongoDB + HAPI = ~12G. Dans les 16G alloués mais serré. Surveiller avec `docker stats`.
- **OpenMRS démarrage long** : 2-3 min pour backend + gateway. Healthchecks avec `start_period` longs (120s).
- **Certificat auto-signé Core** : la console affichera erreur TLS tant que navigateur n'a pas accepté le cert. Documenté pour Phase 4.

### Fichiers créés/mis à jour
- `docker-compose.yml` ✅
- `config/console-default.json` ✅
- `docs/INSTALL_LOG.md` (Phase 3 ajoutée) ✅
- `docs/PHASES.csv` (Phase 2-3 Terminé) ✅
- `docs/COMMANDS_LOG.md` (Phase 3 commandes réelles) ✅

---

## 2026-12-07 01:55 UTC - Prochaine étape : Phase 4 - Démarrage et vérification OpenHIM

### Plan Phase 4
1. `./scripts/start.sh` (sans profil = core seulement : MongoDB + Core + Console)
2. Attendre healthchecks (MongoDB → Core → Console)
3. Vérifier logs : `docker compose logs --tail=100`
4. Tester endpoints :
   - `curl -k https://localhost:8080/heartbeat` → `{"status":"OK"}`
   - `curl -s http://localhost:9000` → HTML console
5. **Premier login navigateur** (toi) :
   - URL : `http://localhost:9000`
   - Compte : `root@openhim.org` / `openhim-password` (défaut)
   - Console impose changement → nouveau mot de passe = `OPENHIM_ROOT_PASSWORD` (du `.env`)
   - Vérifier que l'ancien mot de passe est REFUSÉ après changement
6. Documenter la manipulation exacte (accepter cert auto-signé dans navigateur)

### En attente
- [ ] Lancer `./scripts/start.sh` et valider Phase 4

---

## Note sur GitHub / Push

> **Non, je n'ai pas besoin de ton compte GitHub.** Les règles (CLAUDE.md § "Gestion des erreurs et du temps" et "Traçabilité") disent :
> - "Fais un commit local par phase validée"
> - "**Pas de `git push`**"
> - Le dépôt reste **local uniquement** (pas de remote configuré)
>
> Si tu veux pousser plus tard vers un remote, tu le feras toi-même (`git remote add origin ... && git push -u origin main`). L'agent ne fait pas de `git push`.