---
name: openhim-poc
description: Installer, valider, sauvegarder et dépanner un POC OpenHIM (core, console, MongoDB) relié à HAPI FHIR, DHIS2 et OpenMRS O3 avec Docker Compose sur Mac Apple Silicon. À utiliser pour toute tâche OpenHIM, canaux/clients, healthchecks Docker, ou démarrage/sauvegarde de cette pile.
---

# Skill : POC OpenHIM (Docker, macOS arm64)

Capitalise ce qui a été appris en installant la pile (voir `docs/INSTALL_REPORT.md`, `docs/INSTALL_LOG.md`).
Réponds en français. Les règles du projet de `CLAUDE.md` priment toujours (actions sensibles à valider, secrets, traçabilité).

## Méthode (à suivre dans l'ordre)
1. **Pré-vol en lecture seule** : architecture (`uname -m`), RAM allouée à Docker, ports libres (5000 = AirPlay sur macOS), versions Docker et Compose.
2. **Versions** : vérifier chaque image avec `docker manifest inspect` (arm64 ?) et relever les notes de version. Ne jamais déduire un nom de variable de la mémoire : le lire dans la doc de la version utilisée (`references/pieges.md`).
3. **Secrets** : `.env` en `chmod 600`, hors Git, valeurs jamais affichées. Modèle : `templates/env.example`. Contrôle avant tout commit : `scripts/check-secrets.sh` (compare les valeurs réelles, en clair et en base64).
4. **Compose** : valider avec `docker compose config -q`. Avant tout `up` qui change réseaux ou volumes : `docker compose --dry-run up ...` et vérifier qu'aucun réseau ni volume n'est recréé.
5. **Une phase à la fois** : OpenHIM seul, puis la configuration (clients, canaux : `templates/openhim-import.template.json`), puis chaque système (HAPI, DHIS2, OpenMRS), validation, puis scripts de cycle de vie.
6. **Prouver, pas supposer** : un healthcheck se teste contre une panne et vérifie le contenu (200 + corps attendu). Une cause notée dans un journal est une hypothèse à reproduire.
7. **Verrouiller** : `scripts/lock-versions.sh` écrit `versions.lock` (digests).
8. **Mesurer** : durée de démarrage, latence (médiane sur 20 requêtes), RAM, tests PASS/FAIL, sans jamais inventer une valeur : une valeur non mesurée reste vide.

## Architecture retenue
Un seul réseau `openhim-net`, ports hôte tous sur `127.0.0.1`. Canaux : `/fhir/*` → HAPI, `/dhis2/*` → DHIS2, `/openmrs/*` → passerelle OpenMRS. Clients : authentification par jeton `Custom` (pas de basic).

## Interdits (appris en route)
- Afficher une réponse d'API brute : elle peut contenir un secret (`/metadata` renvoie `customTokenID`). L'écrire dans un fichier `600` et en extraire des champs ciblés.
- Passer un secret en argument de commande ou le coder en dur dans un script ou un journal : utiliser stdin (`curl -K -`) ou lire la variable dans le conteneur.
- Lancer soi-même `reset.sh`, `sudo` ou une suppression de volume : c'est l'utilisateur qui le fait.
- Contourner une règle de permission refusée : expliquer et demander.

## Fichiers du skill
- `references/pieges.md` : pièges techniques et leur correction.
- `scripts/` : `check-secrets.sh`, `lock-versions.sh`, `gen-dhis-conf.sh` (copies ; les versions de travail sont dans `scripts/` du projet).
- `templates/` : `openhim-import.template.json` (placeholders `__XXX__`, aucun secret), `env.example` (noms de variables seulement).
