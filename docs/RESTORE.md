# Sauvegarde et restauration

Les sauvegardes sont créées par `./scripts/backup.sh` dans `backups/<AAAAMMJJThhmmssZ>/`
(dossier 700, fichiers 600, hors Git) :

| Fichier | Composant | Contenu |
|---|---|---|
| `mongodb-openhim.archive.gz`, `mongodb-openhim_atna.archive.gz` | OpenHIM (MongoDB) | une archive par base : clients, canaux, transactions |
| `hapi-h2.tar.gz` | HAPI FHIR | volume de la base H2 (HAPI arrêté pendant la copie) |
| `dhis2.pgdump` | DHIS2 (PostgreSQL) | `pg_dump -Fc` |
| `openmrs.sql.gz` | OpenMRS (MySQL) | `mysqldump --single-transaction` |
| `SHA256SUMS` | | empreintes des fichiers ci-dessus |

**`.env` n'est pas sauvegardé** (il contient les secrets). Sans lui, une réinstallation ne peut pas
rouvrir les bases existantes : conserver une copie séparée, dans un endroit sûr.

## Vérifier une sauvegarde (sans rien écraser)

```
./scripts/restore.sh backups/<dossier> all --verify
```

- MongoDB : restauration dans un conteneur éphémère sans réseau, comptages comparés à la base en service.
- DHIS2, OpenMRS, HAPI : lisibilité de l'archive et plausibilité du contenu (nombre de tables, fichier H2).

## Restaurer pour de bon (écrase les données en service)

**MongoDB** (testé en vérification éphémère ; `--apply` demande de taper `RESTORE`) :

```
./scripts/restore.sh backups/<dossier> mongodb --apply
docker compose restart openhim-core
```

Les procédures ci-dessous sont **documentées mais non testées** par les scripts. À faire avec une
sauvegarde récente de l'état actuel, et à lancer par l'utilisateur.

**DHIS2** (PostgreSQL) :
```
docker compose stop dhis2
docker compose exec -T dhis2-db sh -c 'pg_restore --clean --if-exists --no-owner -U "$POSTGRES_USER" -d "$POSTGRES_DB"' < backups/<dossier>/dhis2.pgdump
docker compose start dhis2
```

**OpenMRS** (MySQL) :
```
docker compose stop openmrs-backend
gzip -dc backups/<dossier>/openmrs.sql.gz | docker compose exec -T openmrs-db sh -c 'MYSQL_PWD="$MYSQL_PASSWORD" mysql -u "$MYSQL_USER" "$MYSQL_DATABASE"'
docker compose start openmrs-backend
```
(le premier démarrage d'OpenMRS après une restauration peut demander un second démarrage, voir `docs/INSTALL_LOG.md`, Phase 6C)

**HAPI FHIR** (volume H2) :
```
docker compose stop hapi-fhir
docker run --rm -i --network none -v openhim-poc-hapi-data:/data busybox:1.37 sh -c 'rm -rf /data/* && tar xzf - -C /data && chown -R 65532:65532 /data' < backups/<dossier>/hapi-h2.tar.gz
docker compose start hapi-fhir
```
(la suppression `rm -rf /data/*` est volontaire : elle remplace le contenu du volume)
