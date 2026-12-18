# Pièges rencontrés et corrections

## OpenHIM
| Piège | Correction |
|---|---|
| Core « starting » indéfiniment | `api_https=true` : le healthcheck doit être en HTTPS (node + https, `rejectUnauthorized:false` en POC) |
| `route.path` remplace tout le chemin | ne pas le définir pour transmettre `/fhir/...` ; pour retirer un préfixe, utiliser `pathTransform` (`s/^\/dhis2//`, `/` échappé) |
| `/metadata` | clés en majuscules : `Clients`, `Channels`, `Users`, `Mediators`, `ContactGroups` ; upsert par `clientID`/`name` (idempotent) ; auth client `Custom` (`customTokenID`) |
| La réponse de `/metadata` contient le jeton | fichier `600`, extraire `model/status/uid` seulement |
| Port hôte 5000 | AirPlay sur macOS : publier le canal HTTP sur 15000 |
| Identifiants par défaut `root@openhim.org` | à changer au premier login, par l'utilisateur dans son navigateur |
| Deux canaux dont les motifs se chevauchent (`^/fhir(/.*)?$` et `^/fhir/Observation(/.*)?$`) : 401 inattendu | Le core choisit le canal **sans regarder le client** : premier canal, par ordre de **priorité**, dont URL et méthode correspondent (sans priorité = en dernier). Les rôles ne sont vérifiés que sur ce canal (`requestMatching.js`, `authorisation.js`). Donner au canal le plus précis une priorité plus forte (ex. 1 contre 10) et le tester par un test négatif (401 attendu pour l'autre client) |
| Quel canal a pris la requête ? | Journal du core : « The channel that matches the request ... is: <canal> », puis « is authorised to access » ou « is not authorised to access any channels ». Il n'indique ni client ni code HTTP : ceux-ci sont dans le Transaction Log de la console |
| Authentification d'un client de canal | Basic (identifiant = Client ID + mot de passe) est activée par défaut dans le core (`enableBasicAuthentication`), en plus du jeton Custom activé par le compose. `api_authenticationTypes` ne concerne que l'API d'admin |
| Config créée dans la console | stockée dans MongoDB seulement, pas dans `config/openhim-import.json` : l'exporter (Export/Import), nettoyer les secrets, fusionner, sinon un `reset.sh` la perd |
| MongoDB exige une authentification | ne pas lire la base sans accord : passer par la console, le Transaction Log ou un export |

## Healthchecks
- `curl -s` réussit sur une 404 ; `curl -f` réussit sur une 302 (page d'attente en initialisation). Exiger un 200 **et** le corps attendu : `curl -fs URL | grep -q motif`.
- DHIS2 : `/api/ping` = 200 avec corps vide ; chemin inconnu = 302 vers la page de login (pas 401).
- OpenMRS : `/openmrs/ws/rest/v1/session` redirige (302) vers `/openmrs/initialsetup` pendant l'initialisation ; tester `grep -q authenticated`.
- HAPI : image distroless (ni shell ni curl) : pas de healthcheck interne ; tester depuis l'hôte `/fhir/metadata`.

## HAPI FHIR (`hapiproject/hapi`)
- Utilisateur `nonroot` (UID 65532), base H2 **en mémoire** par défaut : volume + `SPRING_DATASOURCE_URL=jdbc:h2:file:/data/hapi/h2` + `chown` préalable (conteneur `hapi-init`, busybox, `cap_drop ALL` + `CHOWN`, `network_mode: none`).

## DHIS2
- Sans `dhis.conf` monté, l'application échoue sur l'authentification PostgreSQL : générer `config/dhis.conf` depuis `.env` (`scripts/gen-dhis-conf.sh`), fichier `600`, hors Git.
- PostgreSQL `postgis/postgis` n'a pas de manifeste arm64 : exécuté en émulation amd64.
- Mot de passe par défaut `admin/district` : à changer avant tout usage réel.

## OpenMRS O3 (3.9.x)
- Variables `OMRS_CONFIG_*` (pas `OPENMRS_DB_*`), service `frontend` obligatoire.
- La passerelle a en dur `http://frontend` et `http://backend:8080` : alias réseau `frontend` et `backend`.
- Premier démarrage : erreur « Filters cannot be added... » puis `/openmrs/initialsetup` ; un second démarrage du backend suffit.
- Un second réseau Docker a fait planifier à Compose 5.5.0 la recréation du réseau principal : `--dry-run` avant tout `up`.

## Relais OpenMRS → OpenHIM → HAPI (service `relay`, validé le 2026-12-18)
| Constat | Correction |
|---|---|
| OpenMRS n'envoie rien tout seul | Un relais lit `/openmrs/ws/fhir2/R4/Patient?_lastUpdated=ge<repère>` puis fait `POST /fhir/Patient` sur HAPI, les deux **par les canaux OpenHIM**. Le module FHIR2 est déjà dans l'image O3 (`/metadata` = 200 avant toute modification) : rien à installer |
| 401 du canal ; journal du core : « `<client>` does not have a basic auth password set » puis « not authorised to access any channels » | Le client n'a pas de mot de passe Basic dans la console (même valeur que dans `.env`). Lire le journal du core avant de supposer la cause |
| Un client, deux canaux | `client-openmrs` : rôle `openmrs-client` (lecture OpenMRS) **et** `fhir-client` (écriture HAPI). Un rôle manquant = 401 sur le canal concerné. `fhir-client` autorise aussi PUT/DELETE sur HAPI : à restreindre hors POC |
| Patient créé mais jamais envoyé | Le premier repère est l'heure du premier démarrage : les patients plus anciens sont ignorés (voulu). Rattrapage : `--since`. Pour dater des patients : `--dry-run --since <date>` successifs (compte seulement, rien d'écrit). Créer le patient de test **après** le démarrage |
| Plus de 100 patients : les suivants jamais traités (défaut lu dans le code du 1er script, non reproduit) | Suivre les liens `next` en ne gardant que chemin + requête (jamais l'hôte du lien : les identifiants ne doivent partir que vers le canal OpenHIM) et n'avancer le repère qu'après toutes les pages sans erreur. **Non testé au-delà de 100 patients** |
| Identifiants dans HAPI | HAPI attribue son propre `id` (ex. 1401) et refuse celui d'OpenMRS. Le relais retire `id`/`meta`/`text`, garde l'« OpenMRS ID » (sans `system`) et ajoute l'UUID OpenMRS en identifiant `urn:openmrs:patient-uuid`. `If-None-Exist: identifier=urn:openmrs:patient-uuid|<uuid>` évite les doublons ; le lien UUID → id HAPI est dans `data/relay/map.tsv` |
| Où lire l'id HAPI | Corps de la réponse 201, sinon en-tête `Location`, sinon recherche par identifiant. Seul le journal du relais (`-> HAPI Patient/<id> (HTTP 201)`) est prouvé, pas lequel des trois moyens a servi |
| Écrire l'id HAPI dans OpenMRS | Désactivé tant que `RELAY_IDENTIFIER_TYPE_UUID` et `RELAY_LOCATION_UUID` sont vides ; **jamais testé** |
| Modifications d'un patient | Non propagées : seules les créations partent |

### Service Docker du relais
- Image `python:<x.y.z>-bookworm` (arm64, contient bash, curl, python3, find : vérifié en l'exécutant). Ne transmettre que les variables utiles, jamais `.env` entier : le script lit `.env` s'il existe, sinon l'environnement.
- URL du canal depuis le réseau Docker : `http://openhim-core:5000` (port interne), pas `127.0.0.1:15000`.
- État dans `./data/relay` monté, créé par `start.sh` **avant** Docker ; `user: UID:GID` de l'hôte (501:20 ici) ; `read_only`, `tmpfs /tmp`, `cap_drop ALL`, `no-new-privileges`, `init: true`, aucun port publié.
- `depends_on` seulement vers le core : une dépendance vers un service d'un autre profil fait échouer le compose quand ce profil est inactif.
- Healthcheck d'un service en boucle : le script date `data/relay/last-ok` après chaque cycle sans erreur ; sain si moins de 2 min ; supprimer le témoin au démarrage. **Testé contre pannes** : mot de passe absent (401, unhealthy) ; HAPI arrêté (500 à chaque cycle, repère inchangé, unhealthy) ; HAPI relancé (prêt en 42 s, rattrapage automatique, aucun doublon, healthy).
- Mode `--service` : continue après une erreur et ne journalise que les cycles utiles. Sans lui, le script s'arrête au premier cycle en erreur.
- `start.sh` sans argument inclut le relais et attend qu'il soit sain : sans mot de passe côté console, il échoue après le délai.
- Charge : une lecture toutes les 30 s = environ 2 880 transactions par jour dans MongoDB, corps compris si `responseBody` est actif (calcul, non mesuré) : envisager de ne pas conserver le corps du canal de lecture.

## Console OpenHIM dans le navigateur
| Message | Correction |
|---|---|
| « An error occurred while attempting to connect to the OpenHIM Core on https://localhost:8080 » | Le core peut répondre (`curl -sk https://localhost:8080/heartbeat` = 200) alors que le navigateur refuse son certificat auto-signé. Ouvrir `https://localhost:8080/heartbeat` dans le **même navigateur** et accepter l'exception pour `localhost` (Chrome ou Firefox ; Safari modifie le trousseau). Vérifier d'abord le core, puis le certificat |

## Scripts et shell (macOS)
- bash 3.2 : pas de `mapfile`, pas de `${!var}`, tableaux vides sous `set -u` ; `sed -i ''` (BSD) ; `stat -f '%Lp'`.
- Le shell de l'utilisateur est zsh : lancer les scripts avec `bash script` ; `PIPESTATUS` (bash) vs `pipestatus` (zsh). `bash -n` avant d'exécuter.
- `docker compose ... ps` écrit « Up », pas « running » : tester `(healthy)` ou `service_running`.
- `down` sans `--profile '*'` laisse tourner les services de profil.

## Sauvegarde
- `mongodump` n'a **pas** `--nsInclude` (réservé à `mongorestore`) : une archive par base avec `--db`.
- HAPI (H2 fichier) : arrêter HAPI pendant la copie du volume, le redémarrer et **attendre** `/fhir/metadata` avant de rendre la main (sinon les tests suivants échouent).
- Lire les identifiants dans le conteneur (`sh -c '... "$VAR" ...'`) : aucun mot de passe côté hôte.
- Prouver la restauration : restaurer dans un conteneur éphémère sans réseau et comparer les comptages.
- `.env` n'est pas dans la sauvegarde : le conserver à part.

## Secrets
- Un scan par motifs ne suffit pas (mots de passe courts, base64) : comparer les valeurs de `.env` à ce qui est versionné.
- Un secret versionné une fois reste dans l'historique Git : rotation, puis réécriture d'historique seulement avec accord.
- Un journal de commandes peut contenir des secrets hexadécimaux de 32 caractères ou plus : les masquer.

## Méthode de travail
- Maximum 2 tentatives par correctif, puis rapport avec 2 hypothèses.
- Une règle de permission refusée ne se contourne pas : expliquer et demander (ex. suppression `rm -r`).
- Ne pas lancer un script destructeur « pour tester l'annulation » : l'utilisateur le fait (incident `reset.sh`, voir INSTALL_LOG).
- Expliquer un flux à un utilisateur de niveau intermédiaire **étape par étape** : pour chaque étape, l'instruction, les données envoyées et retournées, le canal, le client et le rôle. Un schéma global et du vocabulaire (client, rôle, canal) ne suffisent pas : une première explication jugée incompréhensible a dû être refaite ainsi.
- Un test de bout en bout se déroule en étapes séparées avec l'utilisateur : dire précisément quand créer la donnée de test, et ne pas supposer qu'elle est postérieure au démarrage (la comparer à l'heure du repère).
- Un hook de garde (probablement le plugin `ecc`, non vérifié) peut refuser une modification tant que des faits ne sont pas énoncés dans le message : les donner, puis renvoyer **tout** le lot d'éditions du fichier (il est refusé en entier). Ne pas contourner par une commande shell.
- Après une longue attente d'un outil (20 minutes observées), relire l'heure (`date -u`) et la comparer au budget de la phase.
