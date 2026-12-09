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
