# Rapport d'installation : OpenHIM POC

Date : 2026-12-09. Hôte : MacBook Apple Silicon (arm64), macOS, Docker 29.7.2 (Docker Desktop, 19,5 Go alloués), Compose 5.5.0.
Journal détaillé : `docs/INSTALL_LOG.md`. Métriques : `docs/PHASES.csv`, `docs/KPI.csv`, `docs/RESSOURCES.csv`.

## 1. Résultat

| Élément | État |
|---|---|
| OpenHIM (MongoDB, core, console) | opérationnel, persistant après redémarrage |
| HAPI FHIR, DHIS2, OpenMRS O3 | opérationnels, chacun derrière un canal OpenHIM (3 canaux de bout en bout) |
| `validate.sh` (avec `VALIDATE_RESTART=1 VALIDATE_FULL_RESTART=1`) | 37 tests : 37 PASS, 0 FAIL, 0 SKIP, 2 WARN (risques acceptés, §7) |
| Cycle de vie | `start.sh` 125 s (tous services prêts), `stop.sh`, `backup.sh` (4 bases), `restore.sh --verify`, `reset.sh` |
| Restauration | MongoDB restauré dans un conteneur éphémère : comptages identiques à la base en service. DHIS2, OpenMRS, HAPI : dump lisible seulement (§7) |

## 2. Versions et digests

Digests complets dans `versions.lock` (généré par `scripts/lock-versions.sh`, sans `docker inspect`).
Le compose utilise des **tags** ; les digests sont une référence de réinstallation, pas encore appliqués au compose.

| Service | Image : tag | Architecture |
|---|---|---|
| MongoDB | `mongo:7.0` | arm64 natif |
| OpenHIM core | `jembi/openhim-core:v8.4.3` | arm64 natif |
| OpenHIM console | `jembi/openhim-console:v1.18.2` | arm64 natif |
| HAPI FHIR | `hapiproject/hapi:v8.12.0-2` | arm64 natif |
| DHIS2 | `dhis2/core:2.41.0` | arm64 natif |
| DHIS2 base | `postgis/postgis:15-3.4` | **amd64 émulé** (pas de manifeste arm64, `uname -m` = x86_64) |
| OpenMRS O3 (backend, frontend, gateway) | `openmrs/openmrs-reference-application-3-*:3.9.x` | arm64 natif |
| OpenMRS base | `mysql:8.0` | arm64 natif |
| Utilitaire (hapi-init) | `busybox:1.37` | arm64 natif |

## 3. Architecture

```
 navigateur / client ──► 127.0.0.1:15000 (canal HTTP)  ┐
                         127.0.0.1:5001  (canal HTTPS) ├─► openhim-core ──► MongoDB (auth)
 navigateur ──► 127.0.0.1:9000 (console) ──► API 8080  ┘        │
                                                                ├─ /fhir/*    ► hapi-fhir:8080  (H2 sur volume)
                                                                ├─ /dhis2/*   ► dhis2:8080 ──► dhis2-db (PostgreSQL)
                                                                └─ /openmrs/* ► openmrs-gateway:80
                                                                                 ├─► openmrs-frontend
                                                                                 └─► openmrs-backend ──► openmrs-db (MySQL)
 Réseau Docker unique : openhim-net (alias frontend, backend pour la passerelle OpenMRS)
```

## 4. URLs, ports et comptes

Tous les ports sont liés à `127.0.0.1` (vérifié : 0 liaison ailleurs).

| Service | URL hôte | Remarque |
|---|---|---|
| Console OpenHIM | http://localhost:9000 | connexion et changement de mot de passe faits par l'utilisateur |
| API du core | https://localhost:8080 | certificat auto-signé |
| Canal HTTP / HTTPS | :15000 / :5001 | le 5000 est pris par AirPlay |
| HAPI FHIR direct | http://localhost:8090/fhir | |
| DHIS2 direct | http://localhost:8085 | |
| OpenMRS direct | http://localhost:8081/openmrs | |
| MongoDB | localhost:27017 | authentification activée |

Comptes (noms seulement, valeurs dans `.env`, `chmod 600`) : `root@openhim.org` (OpenHIM), `client-test` (client OpenHIM, jeton `Custom`), `admin` (DHIS2), `admin` (OpenMRS), utilisateur applicatif PostgreSQL et MySQL.

## 5. Commandes utiles

| But | Commande |
|---|---|
| Tout démarrer (attend la disponibilité) | `./scripts/start.sh` (ou `core`, `hapi`, `dhis2`, `openmrs`) |
| Arrêter sans perdre les données | `./scripts/stop.sh` |
| Valider | `./scripts/validate.sh` (`VALIDATE_RESTART=1`, `VALIDATE_FULL_RESTART=1`) |
| Recharger clients et canaux | `./scripts/openhim-import.sh` |
| Sauvegarder les 4 bases | `./scripts/backup.sh` |
| Vérifier une sauvegarde | `./scripts/restore.sh backups/<dossier> all --verify` |
| Contrôle des secrets | `./scripts/check-secrets.sh [--history]` |
| Verrouiller les versions | `./scripts/lock-versions.sh` |
| **Tout effacer** (utilisateur seulement) | `./scripts/reset.sh` (taper `RESET`) |

## 6. Résultats mesurés

| Mesure | Valeur |
|---|---|
| Démarrage complet (arrêt puis `start.sh`, données conservées) | 125 s |
| GET `Patient/<id>` via OpenHIM, 20 requêtes | médiane 12 ms (direct HAPI : 5 ms) |
| GET `/fhir/metadata` via OpenHIM, 20 requêtes | médiane 290 ms (direct : 150 ms) ; réponse volumineuse |
| RAM mesurée de la pile | ≈ 5,13 Go (`docs/RESSOURCES.csv`) ; DHIS2 1,92 Go est le plus gros |
| Durée phases 0 à 5 | 3847 min **calendaires** : la phase 4 (3789 min) inclut deux jours d'attente de l'utilisateur. Le temps actif n'a pas été mesuré. |

Indicateurs non mesurés, laissés vides : n° 6 (correctifs relancés plus de 2 fois : le journal ne permet pas de les compter de façon fiable) et n° 8 (réinstallation depuis zéro : demande un `reset.sh`, lancé par l'utilisateur).

KPI n° 13 = 7 : images dont le tag n'est pas une version exacte (`busybox:1.37`, `mongo:7.0`, `mysql:8.0`, `postgis:15-3.4`, `openmrs-*:3.9.x` ×3). Aucune n'utilise `latest`.

## 7. Limites connues et risques acceptés

| # | Limite | Statut |
|---|---|---|
| 1 | Mot de passe root OpenHIM de 8 caractères, **présent en clair dans l'historique Git** (commits `2d0092c`, `dfca865`). Dépôt local, jamais poussé. | **Risque ouvert** : rotation et réécriture d'historique non faites (décision utilisateur) |
| 2 | DHIS2 `admin/district` et OpenMRS `admin/Admin123` encore actifs | Risque accepté par l'utilisateur, `[WARN]` à chaque test |
| 3 | Les routes OpenHIM utilisent les comptes superutilisateurs de DHIS2 et OpenMRS | À remplacer par un compte à droits limités |
| 4 | Certificat auto-signé ; healthcheck du core avec `rejectUnauthorized:false` | POC |
| 5 | Jeton client en clair sur le canal HTTP local (15000) | Utiliser 5001 (HTTPS) hors POC |
| 6 | `DELETE` autorisé sur le canal HAPI | À restreindre |
| 7 | OpenMRS : base sur le même réseau `openhim-net` (isolation perdue) ; `MYSQL_ROOT_PASSWORD` égal au mot de passe applicatif ; MySQL 8.0 au lieu de MariaDB 10.11.7 | Connu |
| 8 | DHIS2 : `/opt/dhis2/files` sans volume ; `encryption.password` non défini | À corriger avant usage réel |
| 9 | HAPI sans healthcheck (image sans shell) ; `start.sh` le teste en HTTP | Connu |
| 10 | Base PostgreSQL de DHIS2 en émulation amd64 | Performances moindres |
| 11 | Restauration testée en conditions réelles pour MongoDB seulement ; DHIS2, OpenMRS, HAPI : procédures documentées (`docs/RESTORE.md`), non testées | À tester |
| 12 | `.env` absent des sauvegardes | Le conserver séparément |
| 13 | Chaque run de `validate.sh` crée un Patient synthétique dans HAPI | Données de test uniquement |
| 14 | Sauvegardes partielles résiduelles dans `backups/` (3 dossiers) | Suppression à faire par l'utilisateur |

## 8. Dépannage

| Symptôme | Cause connue | Action |
|---|---|---|
| Core « starting » indéfiniment | healthcheck en HTTP alors que `api_https=true` | healthcheck https (déjà corrigé) |
| Un healthcheck « réussit » alors que le service est KO | `curl -f` accepte une redirection 302 | exiger 200 et le corps attendu |
| `/session` OpenMRS en 302 vers `/openmrs/initialsetup` | première initialisation | redémarrer le backend une fois |
| DHIS2 : webapp morte, erreur d'authentification PostgreSQL | `dhis.conf` absent | `scripts/gen-dhis-conf.sh` (appelé par `start.sh`) |
| HAPI perd ses données au redémarrage | base H2 en mémoire par défaut | volume + `SPRING_DATASOURCE_URL=jdbc:h2:file:` (en place) |
| Canal HAPI : 500 juste après une sauvegarde | HAPI redémarre | `backup.sh` attend maintenant `/fhir/metadata` |
| Port 5000 refusé | AirPlay Receiver (macOS) | utiliser 15000 |
| `${!var}` ou `mapfile` en échec | bash 3.2 (macOS) et shell zsh | scripts compatibles bash 3.2, lancer avec `bash` |

## 9. Checklist de passage en pré-production

| ☐ | Point |
|---|---|
| ☐ | Changer le mot de passe root OpenHIM, **purger l'historique Git** si le dépôt est partagé |
| ☐ | Changer les mots de passe par défaut DHIS2 et OpenMRS ; créer des comptes de service à droits limités pour les routes |
| ☐ | TLS signé par une autorité de confiance ; désactiver le canal HTTP ; supprimer `rejectUnauthorized:false` |
| ☐ | Secrets dans un gestionnaire (Vault, secrets Docker/Kubernetes), plus de `.env` |
| ☐ | MongoDB avec authentification (en place), mot de passe applicatif distinct du root, jeu de réplicas |
| ☐ | Sauvegardes planifiées, chiffrées, hors machine ; restauration testée pour **chaque** base |
| ☐ | Supervision et alertes (healthchecks, journaux centralisés, audit OpenHIM) |
| ☐ | Scan des images (Trivy ou équivalent) ; images référencées par digest (`versions.lock`) ; mise à jour planifiée |
| ☐ | Restreindre les méthodes HTTP des canaux ; limiter les rôles des clients |
| ☐ | Volumes pour `/opt/dhis2/files` ; `encryption.password` DHIS2 ; PostgreSQL arm64 natif |
| ☐ | Réseaux séparés (base OpenMRS isolée), ressources limitées par service |
| ☐ | Données réelles : cadre juridique et consentement (aucune donnée réelle dans ce POC) |

## 10. Écarts avec la mission

- Le tableau de faits de la mission marquait plusieurs points « non vérifié » : ils ont été vérifiés (arm64 par `docker manifest inspect`, authentification de l'API par jeton, `-q` et `--no-interpolate` par l'aide de Compose).
- Mission : « MongoDB avec authentification » en pré-production : déjà en place dans le POC.
- Mission : `backup.sh` = `mongodump` ; étendu aux 4 bases à ta demande.
- Seule la base de référence OpenMRS (MariaDB 10.11.7) n'a pas été retenue : MySQL 8.0 fonctionne.
