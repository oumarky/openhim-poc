# Pack agent OpenHIM v2 — mode d'emploi

## Contenu
| Fichier | Rôle |
|---|---|
| `AGENT_PROMPT.md` | Mission de l'agent : phases, questions, définition de « terminé » |
| `CLAUDE.md` | Règles permanentes chargées à chaque session (autonomie, secrets, erreurs, format) |
| `.claude/settings.json` | Garde-fous techniques : commandes autorisées, à confirmer, interdites |
| `LISEZMOI.md` | Ce guide |

## Installation du pack
1. Créez le dossier de travail : `mkdir -p ~/projets/openhim-poc`
2. Décompressez le zip dans ce dossier. Le dossier `.claude` est caché dans le Finder : affichez les fichiers cachés avec Cmd + Maj + point.
3. Vérifiez le contenu : `cd ~/projets/openhim-poc && ls -la`
4. Vérifiez que le JSON est valide : `python3 -m json.tool .claude/settings.json > /dev/null && echo OK`

## Lancement
1. Lancez Docker Desktop et attendez qu'il soit stable.
2. Dans le dossier du projet, tapez `claude` (mode d'autorisation par défaut).
3. Tapez `/permissions` : vous devez voir les règles de `.claude/settings.json`.
4. Premier message : « Lis AGENT_PROMPT.md et applique-le. Commence par la Phase 0 en lecture seule, puis pose-moi les 13 questions en une seule liste. »
5. Répondez aux 13 questions, puis validez phase par phase.

## Reprise après une interruption
Relancez `claude --continue` dans le même dossier, ou `claude` puis : « Reprends à la dernière phase validée d'après docs/INSTALL_LOG.md ».

## Relais automatique OpenMRS → HAPI FHIR
- Démarrage : `bash scripts/start.sh core hapi openmrs relay`. Le service `relay` envoie les nouveaux patients toutes les 30 s.
- Prérequis (console OpenHIM) : `client-openmrs` avec le mot de passe Basic égal à `CLIENT_OPENMRS_PASSWORD` de `.env`, et les rôles `openmrs-client` et `fhir-client`.
- Suivi : `docker compose --profile relay logs -f relay`. L'état `healthy` indique un cycle réussi dans les 2 dernières minutes.
- Seules les créations sont envoyées, pas les modifications. Données synthétiques uniquement.

## Ce que vous faites vous-même
- Le premier login OpenHIM et le changement de mot de passe, dans votre navigateur.
- `scripts/reset.sh`, toute suppression de volume et tout `sudo`, dans votre terminal.
- Le remplissage du classeur de suivi à partir de `docs/PHASES.csv`, `docs/KPI.csv` et `docs/RESSOURCES.csv`.

## Limites à connaître
- Les règles de `settings.json` sont des garde-fous, pas une barrière de sécurité absolue : une règle sur un argument de commande peut être contournée en changeant la forme de la commande. Gardez le mode d'autorisation par défaut et lisez les commandes avant d'approuver.
- Interdire la lecture d'un fichier avec l'outil `Read` n'interdit pas `cat` : le pack ajoute des règles `Bash` pour `.env`, mais la prudence reste nécessaire.
- Le fichier est en JSON strict : pas de commentaires ni de virgule finale, sinon les réglages sont ignorés.

## Sécurité et gouvernance
- Ne mettez jamais `.env`, `backups/` ni les volumes dans Git.
- Données synthétiques uniquement. Pour des données de santé réelles, faites d'abord une analyse réglementaire.
- Versionnez ce pack (v2, v3…) avec un court journal des changements.
