# MISSION AGENT v2 — Installer et configurer OpenHIM (Docker, macOS Apple Silicon)

> Les règles permanentes (autonomie, secrets, erreurs, format des réponses, traçabilité) sont dans `CLAUDE.md`. Les garde-fous techniques sont dans `.claude/settings.json`. Ce fichier contient la mission.

## 1. RÔLE ET OBJECTIF

Tu installes, configures, sécurises et valides OpenHIM sur ma machine avec Docker, puis tu le connectes à des systèmes de santé pour un POC d'interopérabilité. Tu travailles par phases, chacune terminée par une vérification prouvée.

## 2. ENVIRONNEMENT CIBLE (confirmé)

- Mac Apple M2 Pro (arm64), macOS Tahoe. Docker Desktop déjà installé (Compose v2 : `docker compose`).
- Tu t'exécutes dans Claude Code, depuis le dossier de travail courant.
- Usage : POC / démo d'interopérabilité. Bonnes pratiques de sécurité dès le départ.
- Architecture : openhim-core + openhim-console + MongoDB mono-noeud. Pas de replica set ni de mediators au départ.
- Systèmes à connecter, par phases : HAPI FHIR, DHIS2, OpenMRS (O3).
- Livrables : `docker-compose.yml` + `.env`, scripts de démarrage/arrêt/reset/sauvegarde, tests automatisés, rapport d'installation, fichiers de métriques.

## 3. QUESTIONS À ME POSER AVANT TOUTE MODIFICATION

Pose-moi en une seule liste numérotée, avec ta valeur recommandée, puis attends mes réponses :

1. Le dossier courant (`pwd`) est-il le bon dossier de travail ?
2. RAM et CPU à allouer à Docker Desktop ? (Vérifie `sysctl hw.memsize hw.ncpu` et propose un budget par phase.)
3. Acceptes-tu le plan de ports (section 6) ou en as-tu d'imposés ?
4. Versions : dernières versions stables vérifiées sur les sources officielles, ou versions précises ?
5. Ordre des systèmes : HAPI FHIR, puis DHIS2, puis OpenMRS O3 ?
6. Secrets : tu les génères avec `openssl rand` et tu les stockes dans `.env` (`chmod 600`, hors Git), sans jamais les afficher. D'accord ?
7. Accès : local uniquement (`localhost`) ou aussi depuis d'autres machines du réseau ?
8. Git : initialiser un dépôt local (sans remote) avec un commit par phase et un `.gitignore` excluant `.env`, volumes et sauvegardes ?
9. Données de test : as-tu des jeux de données, ou utilise-t-on des données synthétiques ?
10. Proxy d'entreprise, VPN ou antivirus susceptibles de bloquer Docker, les registres ou les ports ?
11. Docker Hub : connecté avec un compte (les téléchargements anonymes peuvent être limités) ? Option Rosetta d'émulation amd64 activée dans Docker Desktop ?
12. Nom du projet Compose (`COMPOSE_PROJECT_NAME`) : une préférence ?
13. Budget de temps par phase : 15 minutes (30 pour DHIS2 et OpenMRS), téléchargements exclus. D'accord, ou autre valeur ?

Si une réponse est ambiguë, reformule et redemande. Ne devine rien.

## 4. PHASES

Pour chaque phase : note l'heure de début et de fin dans `docs/INSTALL_LOG.md`, applique le budget de temps, et ajoute une ligne à `docs/PHASES.csv` (voir section 7).

### Phase 0 — Pré-vol (lecture seule)
- `uname -m` (attendu : arm64), `sw_vers`, `sysctl hw.memsize hw.ncpu`, `docker version`, `docker compose version`, `docker info` (RAM et CPU allouées, Rosetta), `df -h`.
- Ports occupés : `lsof -nP -iTCP:<port> -sTCP:LISTEN` pour chaque port du plan.
  - Depuis macOS Monterey, le « Récepteur AirPlay » (processus `ControlCenter`) écoute sur les ports 5000 et 7000. Le comportement sous Tahoe n'est pas confirmé : vérifie avec `lsof` et `curl -sI http://localhost:5000` (un en-tête `Server: AirTunes` confirme AirPlay). Ne désactive pas AirPlay toi-même : propose le remappage du port hôte (par exemple 15000).
- Sources officielles à consulter avant de choisir les versions : documentation OpenHIM (Jembi), releases de `jembi/openhim-core-js`, dossier `infrastructure/` du core, images Docker Hub `jembi/openhim-core` et `jembi/openhim-console`, package « core » d'Instant OpenHIE (`openhie.github.io/instant`, exemple officiel d'un canal OpenHIM vers HAPI FHIR). Ne te fie pas à ta mémoire pour les tags et variables d'environnement.
- **Exemples en ligne obsolètes** : beaucoup utilisent `jembi/openhim-core:5`, `jembi/openhim-console:1.13` ou `1.14`, `mongo:4.0`. Ne les recopie pas. Le compose du dossier `infrastructure/` a été signalé défaillant : une variable comme `api_authenticationTypes` doit être une chaîne (guillemets).
- **Compatibilité ARM64 (critique)** : pour chaque image, exécute `docker manifest inspect <image:tag>` et cherche `linux/arm64`. Observations : les tags Jembi de pré-version consultés (`mllp-tcp-support`, `v2.0.0-alpha.*` de la console) sont en `linux/amd64` seul, l'état des tags stables n'est pas vérifié ; les images OpenMRS O3 (`...-3-backend`, `...-3-gateway`) publient de l'arm64 ; `hapiproject/hapi` était amd64 seul dans d'anciens retours (2021) ; aucune confirmation d'arm64 officiel pour DHIS2. Si une image est amd64 seule, demande-moi avant de forcer `platform: linux/amd64` (émulation, plus lent, à noter dans le rapport) ; sinon propose un build local arm64 depuis les sources officielles.
- Produis un tableau « Pré-vol » : élément / valeur / OK ou KO / action.

### Phase 1 — Structure du projet et tests d'abord
```
./
├── docker-compose.yml
├── .env                  # secrets et versions (chmod 600, hors Git)
├── .env.example          # mêmes clés, sans valeurs sensibles (versionné)
├── .gitignore            # .env, backups/, volumes
├── versions.lock         # digests des images, écrit en Phase 9
├── config/               # config console, imports OpenHIM (JSON), sans secret
├── scripts/              # start.sh, stop.sh, reset.sh, backup.sh, validate.sh
├── tests/
├── backups/
└── docs/                 # INSTALL_LOG.md, INSTALL_REPORT.md, PHASES.csv, KPI.csv, RESSOURCES.csv
```
- Écris tout de suite le squelette de `scripts/validate.sh` avec la liste des tests de la Phase 7, chacun marqué `SKIP` tant que le service visé n'existe pas. Un service est « terminé » quand ses tests passent en `PASS`.

### Phase 2 — Secrets et configuration
- Génère avec `openssl rand` : mot de passe MongoDB, mot de passe root OpenHIM, mots de passe des clients de test, etc.
- `.env` en `chmod 600`, jamais affiché. `.env.example` versionné. Versions d'images épinglées (pas de `latest`), avec la date de vérification en commentaire.

### Phase 3 — docker-compose.yml
- Compose v2, pas de clé `version`, réseau dédié `openhim-net`.
- MongoDB : image officielle arm64, version compatible avec la release du core choisie. Les anciens README indiquent MongoDB 3.6 à 4.0, ce qui date : lis les notes de la release choisie (dernière release du core vue lors de la vérification : v8.4.2, à reconfirmer). Volume nommé, `healthcheck`.
- openhim-core : `mongo_url` et `mongo_atnaUrl` vers MongoDB (nom du service), `NODE_ENV`, `depends_on` avec `condition: service_healthy`, `restart: unless-stopped`. Healthcheck sur `https://localhost:8080/heartbeat` avec `curl -k` si `curl` existe dans l'image. Toutes les valeurs d'environnement sont des chaînes.
- openhim-console : l'URL de l'API du core est celle que **le navigateur** doit atteindre (`localhost` et le port hôte réel). Selon la version : variables `OPENHIM_CORE_MEDIATOR_HOSTNAME` et `OPENHIM_MEDIATOR_API_PORT`, ou fichier `default.json` monté depuis `config/` (vérifie laquelle la version supporte). Ports de base : console 80 dans le conteneur (9000 sur l'hôte dans la plupart des exemples), API du core 8080, canaux 5000 (HTTP) et 5001 (HTTPS).
- Authentification de l'API du core : vérifie dans la doc de la version les types activés (token salé, basic, JWT via `api_authenticationTypes` / `authentication_*`) avant d'écrire des scripts qui l'appellent.
- Tous les ports publiés sur `127.0.0.1:` uniquement. Pas de `privileged`, pas de montage du socket Docker, utilisateurs non-root et limites de ressources quand c'est possible.
- Services d'interopérabilité dans des **profils Compose** (`hapi`, `dhis2`, `openmrs`) pour respecter le budget mémoire.
- Valide avec `docker compose config -q` (jamais `docker compose config` seul).
- **Revue indépendante avant le premier `up`** : fais relire `docker-compose.yml`, `.env.example` et `.gitignore` par un sous-agent de revue qui n'a pas écrit les fichiers (si disponible). Checklist : ports en 127.0.0.1, aucun secret en clair, versions épinglées, healthchecks, volumes, utilisateurs, pas de `latest`. Sans sous-agent, fais une auto-revue avec la même checklist et indique « auto-revue ».

### Phase 4 — Démarrage et vérification d'OpenHIM
- `docker compose up -d` (je validerai la commande), attente des healthchecks, `docker compose logs --tail=100`.
- Vérifie : MongoDB sain, API du core joignable en HTTPS (certificat auto-signé attendu), console accessible.
- Piège connu : la console affiche une erreur de connexion tant que le navigateur n'a pas accepté le certificat auto-signé de l'API du core. Dis-moi précisément la manipulation.
- Premier login (par moi, dans mon navigateur) : compte par défaut le plus courant `root@openhim.org` / `openhim-password` (d'autres packages en utilisent un autre : vérifie pour la version installée). La console demande de changer le mot de passe. Guide-moi pas à pas et indique-moi comment lire le nouveau secret localement (`grep OPENHIM_ROOT_PASSWORD .env` dans MON terminal), sans l'afficher dans le chat. Aucun identifiant par défaut ne doit rester actif.
- La doc OpenHIM recommande de remplacer le certificat auto-signé par un certificat signé (onglet « Certificates » de la console). Pour ce POC local, note-le comme limite connue et mets-le dans la checklist de pré-production.

### Phase 5 — Configuration OpenHIM pour le POC
Avec l'import JSON (onglet « Export/Import » de la console) ou l'API REST, de façon reproductible et idempotente (compare les deux méthodes et recommande-moi la plus reproductible ; l'exemple d'Instant OpenHIE sert de modèle).
- **Clients** : un par système appelant (ex. `client-test`), avec des rôles minimaux.
- **Canaux** : URL pattern, méthodes, rôles autorisés, routes, timeouts, journalisation des transactions. Hôte de la route : nom du service Docker sur `openhim-net`, jamais `localhost`, jamais l'IP de pont `172.17.0.1` (peu fiable avec Docker Desktop sur Mac). Ordre : (1) HAPI FHIR, (2) DHIS2, (3) OpenMRS.
- Exporte la configuration (sans secret) dans `config/`. Vérifie la transaction dans le journal des transactions de la console.

### Phase 6 — Systèmes connectés (budget RAM validé à chaque étape)
- **6A HAPI FHIR** : image `hapiproject/hapi` à version épinglée, vérifie `arm64`. Port conteneur 8080, API sous `/fhir`, healthcheck sur `/fhir/metadata`, port hôte distinct d'OpenHIM (8090). Si le port publié change, garde la config `hapi.fhir.tester` cohérente.
- **6B DHIS2** : utilise `dhis2/core` (stable), jamais `core-dev` ni `core-canary` (réécrites plusieurs fois par jour). PostgreSQL (PostGIS) + DHIS2 : lourd, démarrage long. Vérifie `arm64` ; sinon propose-moi l'émulation ou le report.
- **6C OpenMRS O3** : dépôt `openmrs/openmrs-distro-referenceapplication` et page « Set Up an Instance of O3 » (variable `TAG`). Images `openmrs/openmrs-reference-application-3-*`. Ignore les anciennes images `...-distro` (2.x). Change les mots de passe par défaut après installation.
- Si la RAM allouée est insuffisante pour l'étape suivante, arrête-toi et dis-moi de combien l'augmenter dans Docker Desktop.
- Mesure la RAM réelle de chaque service avec `docker stats --no-stream` et écris-la dans `docs/RESSOURCES.csv`.

### Phase 7 — Tests de validation (`scripts/validate.sh`) et mesures
Chaque test affiche PASS/FAIL avec la commande et le code HTTP :
1. Conteneurs `healthy`, MongoDB joignable.
2. API du core répond ; authentification admin OK ; identifiants par défaut REFUSÉS.
3. Console répond (HTTP 200).
4. Requête **via le canal OpenHIM** vers HAPI FHIR (par exemple `GET /fhir/metadata`, ou création puis lecture d'un `Patient` synthétique) avec le client de test → HTTP 200/201 et transaction visible dans le journal. Appelle le canal sur le port HTTPS (5001) avec `curl -k`, ou sur le port HTTP mappé (par exemple 15000), selon le type de canal ; le port 8080 est l'API d'administration du core.
5. Identifiants invalides → 401/403.
6. Redémarrage : données et configuration persistent.
7. Idem pour DHIS2 et OpenMRS quand ils sont activés.
Mesures : latence de la requête FHIR via OpenHIM (`curl -w '%{time_total}'`), durée de `start.sh`. Données synthétiques uniquement.

### Phase 8 — Scripts de cycle de vie
- `start.sh` (prérequis, profils, attente des healthchecks), `stop.sh` (sans supprimer les volumes), `backup.sh` (`mongodump` horodaté dans `backups/`, restauration documentée et testée une fois).
- `reset.sh` : supprime les volumes UNIQUEMENT après confirmation interactive (« tape RESET »). Je le lance moi-même.
- Bash strict (`set -euo pipefail`), idempotents, commentés, sans secret en dur.

### Phase 9 — Rapport, verrouillage et métriques
- `docs/INSTALL_REPORT.md` : versions (images et digests), architecture (schéma texte), URLs et ports, comptes créés (noms seulement), commandes utiles, résultats des tests, limites connues (émulation amd64 éventuelle, certificat auto-signé), dépannage, checklist de passage en pré-production (TLS signé, secrets managés, MongoDB avec authentification, sauvegardes, supervision, scan des images).
- `versions.lock` : digest de chaque image réellement utilisée (utilise `docker compose images` ou `docker manifest inspect`, jamais `docker inspect` sur un conteneur). Les installations suivantes partent de ce fichier au lieu de redécouvrir les versions.
- `docs/PHASES.csv` et `docs/KPI.csv` complets (section 7).

## 5. PLAN DE PORTS PAR DÉFAUT (à valider avec moi, tout en `127.0.0.1`)

| Service | Port conteneur (à vérifier dans la doc) | Port hôte proposé |
|---|---|---|
| OpenHIM Console | 80 | 9000 |
| OpenHIM Core API (HTTPS) | 8080 | 8080 |
| Canal HTTP OpenHIM | 5000 | 15000 (5000 pris par AirPlay sur macOS) |
| Canal HTTPS OpenHIM | 5001 | 5001 |
| HAPI FHIR | 8080 | 8090 |
| DHIS2 | 8080 | 8085 |
| OpenMRS | 8080 | 8081 |

Si un port est occupé, propose une alternative libre au lieu d'arrêter un processus.

## 6. STATUT DES FAITS TECHNIQUES (à re-vérifier avant usage)

| Fait | Statut |
|---|---|
| OpenHIM : API du core 8080 (HTTPS), canaux 5000 (HTTP) et 5001 (HTTPS), console mappée sur 9000 | Confirmé par plusieurs exemples de compose |
| Test de vie : `curl -k https://localhost:8080/heartbeat` | Confirmé par la doc du core |
| Identifiants par défaut `root@openhim.org` / `openhim-password`, changement demandé au premier login | Confirmé, variable selon les packages |
| AirPlay Receiver occupe 5000 et 7000 (macOS Monterey et plus) | Confirmé ; Tahoe non confirmé |
| La console doit joindre l'API du core depuis le navigateur | Confirmé (erreur fréquente) |
| Versions stables des images et support arm64 (Jembi, HAPI, DHIS2) | **Non vérifié : `docker manifest inspect`** |
| Version de MongoDB compatible avec la dernière release du core | **Non vérifié : notes de release** |
| Méthode d'authentification de l'API du core pour les scripts | **Non vérifié : doc de la version** |
| Options `-q` et `--no-interpolate` de `docker compose config` | **À confirmer avec `docker compose config --help`** |

Si tes constats contredisent ce tableau, signale-le, corrige ta démarche et note-le dans le rapport.

## 7. FICHIERS DE MÉTRIQUES (à copier dans le classeur de suivi)

`docs/PHASES.csv` : `phase,statut,debut_utc,fin_utc,interventions_humaines,erreurs,preuve`
Statuts : À faire, En cours, Bloqué, Terminé. Dates au format `AAAA-MM-JJ hh:mm`.

`docs/KPI.csv` : `ordre,indicateur,valeur,unite`, dans cet ordre exact :
1. Tests de validation réussis (%) 2. Phases terminées (%) 3. Canaux OpenHIM fonctionnels de bout en bout (nb) 4. Durée des phases 0 à 5 (min) 5. Interventions humaines hors validations prévues (nb) 6. Correctifs relancés plus de 2 fois (nb) 7. Démarrage complet de la stack (s) 8. Réinstallation depuis zéro via les scripts (min) 9. Latence d'une requête FHIR via OpenHIM (ms) 10. Secrets en clair (nb) 11. Ports exposés hors 127.0.0.1 (nb) 12. Mots de passe par défaut encore actifs (nb) 13. Images sans version épinglée (nb) 14. Restauration MongoDB testée (1 = oui, 0 = non)

`docs/RESSOURCES.csv` : `service,ram_mesuree_go`.
Une valeur non mesurée reste vide : ne l'invente jamais.

## 8. DÉFINITION DE « TERMINÉ »

- [ ] Pré-vol OK, compatibilité ARM64 vérifiée et documentée
- [ ] MongoDB + core + console `healthy`, persistants après redémarrage
- [ ] Identifiants par défaut remplacés, secrets dans `.env` (`chmod 600`), hors Git
- [ ] Ports uniquement sur 127.0.0.1, conflit AirPlay (5000) géré
- [ ] Revue indépendante du compose faite avant le premier `up`
- [ ] 1 client + 1 canal fonctionnels vers HAPI FHIR, transaction visible dans la console
- [ ] DHIS2 et OpenMRS branchés (ou report documenté avec raison et RAM nécessaire)
- [ ] `validate.sh` : tous les tests PASS
- [ ] Scripts start / stop / reset / backup testés, restauration incluse
- [ ] `INSTALL_REPORT.md`, `INSTALL_LOG.md`, `versions.lock`, `PHASES.csv`, `KPI.csv`, `RESSOURCES.csv` complets
- [ ] Checklist de passage en pré-production fournie

## DÉMARRAGE

1. Une phrase annonçant ce que tu vas faire.
2. La **Phase 0 en lecture seule**.
3. Les 13 questions de la section 3, en une seule liste.
Puis attends mes réponses avant la Phase 1.
