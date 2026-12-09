# Parcours OpenHIM : plan de 2 semaines (OpenMRS, FHIR, DHIS2)

Dec 8, 2026 · @OUMAR

## Objectif et hypothèses

Ce plan mène un débutant à relier OpenMRS, FHIR et DHIS2 avec OpenHIM en 14 jours, en codant uniquement en Node.js.

| Élément | Valeur retenue |
| --- | --- |
| Outil | OpenHIM (Open Health Information Mediator), maintenu par Jembi Health Systems |
| Cas d'usage cible | OpenMRS vers FHIR, et OpenMRS vers DHIS2 |
| Niveau | Débutant |
| Environnement | Docker installé, RAM suffisante |
| Rythme supposé | 2 h par jour en semaine, 4 h le week-end |
| Contexte | Apprentissage, avec données fictives uniquement (à confirmer si projet réel) |
| Versions visées | Core série 8.5.x, console 1.18.x |

Deux points à confirmer : votre disponibilité réelle, et si vous travaillez sur un projet réel (ONG, ministère, hôpital). Un projet réel renforce les exigences de sécurité et de conformité décrites plus bas.

## Architecture cible

Les deux flux traversent OpenHIM, qui centralise l'authentification, le routage et l'audit ; seul le flux B exige une transformation, car DHIS2 attend des données agrégées et non des patients.

&#91;embedded content: architecture cible · 2 flux, 1 couche d'interopérabilité\]

Flux A : le channel route les ressources FHIR vers HAPI FHIR. Flux B : un mediator Node.js transforme les données patient en agrégats avant l'envoi à DHIS2. Réalisez le flux A en premier.

## Choix du langage

Codez uniquement en Node.js pendant ces deux semaines : c'est le seul langage qui dispose de tutoriels officiels Jembi complets (Scaffold et Orchestrator).

| Langage | Atouts | Limites | Usage dans ce plan |
| --- | --- | --- | --- |
| Node.js | Tutoriels officiels, bibliothèque `openhim-mediator-utils` maintenue, même langage qu'OpenHIM | JavaScript asynchrone à apprivoiser | Écriture (J5 à J11) |
| Python | Syntaxe simple | La bibliothèque `openhim-mediator-utils-py` utilise une authentification dépréciée et provoque des échecs d'enregistrement | Hors plan, à considérer plus tard |
| Java | Utilisé pour les mediators nationaux, par exemple en Tanzanie | Plus lourd (moteur Akka, Maven) | Lecture seule (J12) |

Le niveau Node.js minimal à atteindre avant J6 : déclarer des fonctions, utiliser `async/await`, lancer un serveur Express et lire du JSON.

## Plan jour par jour

La semaine 1 pose les bases (installation, sécurité, premier mediator) ; la semaine 2 applique OpenHIM à vos deux flux, en commençant par le plus simple (flux A, FHIR).

### Semaine 1 : fondations

| Jour | Objectif | Actions | Ressources | Livrable |
| --- | --- | --- | --- | --- |
| J1 | Concepts et installation (3 h) | Cours OpenHIE Academy 101 en français. Lire « About » et « Key Components ». Copier le docker-compose officiel, épingler core v8.5.x et console v1.18.x, lancer `docker-compose up -d`, ouvrir `https://localhost:8080/heartbeat`, accepter le certificat, changer le mot de passe root. | [OpenHIE Academy](https://academy.ohie.org/) · [About](https://openhim.org/docs/introduction/about/) · [Key Components](https://openhim.org/docs/introduction/key-components/) · [Prérequis](http://openhim.org/docs/getting-started/prerequisites/) · [Installation](https://openhim.org/docs/getting-started/install/) | OpenHIM local, mot de passe changé, versions notées |
| J2 | Premier client et channel | Créer un client (Basic Auth), un rôle et un channel `^/test$` vers un service HTTP de test. Tester avec `curl` ou Postman, lire la transaction dans la console. | [Configuration](http://openhim.org/docs/getting-started/configuration/) · [Authentification](http://openhim.org/docs/configuration/authentication/) · [Channels](https://openhim.org/docs/configuration/channels/) | Une transaction visible dans la console |
| J3 | Sécurité de base | Passer le client en mutual TLS, restreindre le channel par rôle, activer l'audit ATNA. | [Certificats](https://openhim.org/docs/configuration/certificates/) · [Auditing](https://openhim.org/docs/user-guide/auditing/) | Channel protégé et audité |
| J4 | Bases Node.js | Lancer un serveur Express qui répond en JSON, puis le brancher comme route d'un channel. | Aucune ressource vérifiée pour Node.js lui-même | Un service Express joint via OpenHIM |
| J5 | Premier mediator | Suivre le Scaffold Mediator (version Docker) : le mediator doit apparaître dans la console. | [Scaffold](https://openhim.org/docs/tutorial/mediators/basic-scaffold/) · [Dépôt tutoriel](https://github.com/jembi/openhim-mediator-tutorial/blob/master/1_Scaffold_OpenHIM_Mediator.md) · [Vidéo](https://www.youtube.com/watch?v=s-l60WMiZw8) (titre non confirmé) | Mediator enregistré |
| J6 (week-end, 4 h) | Orchestration | Suivre le tutoriel Orchestrator : un mediator qui appelle plusieurs services et agrège les réponses. | [Orchestrator](https://openhim.org/docs/tutorial/mediators/orchestrator/) | Mediator qui appelle 2 services |
| J7 | Bilan | Refaire J2 à J6 de mémoire, sans la documentation. Poser les blocages sur Discourse (tag #openhim). | [OpenHIE Discourse](https://discourse.ohie.org/) | Liste des points bloquants |

### Semaine 2 : OpenMRS, FHIR, DHIS2

| Jour | Objectif | Actions | Ressources | Livrable |
| --- | --- | --- | --- | --- |
| J8 | Transformation sans code | Installer le Mapping Mediator (replica set MongoDB), regarder la vidéo, transformer un message simple. | [Documentation](https://jembi.github.io/openhim-mediator-mapping/docs/gettingStarted/setup/) · [Vidéo](https://www.youtube.com/watch?v=I6NTXZvJxW0) | Un message transformé |
| J9 | Flux A : FHIR | Déployer un serveur HAPI FHIR en local et router un `Patient` fictif via un channel OpenHIM. | [Architecture OpenHIM Platform](https://jembi.gitbook.io/openhim-platform/architecture) | Patient fictif stocké via OpenHIM |
| J10 | Flux A : OpenMRS | Étudier comment OpenMRS pousse du FHIR dans OpenHIM, puis dessiner le flux à la main. | [openmrs-clinical-data-repository](https://github.com/mherman22/openmrs-clinical-data-repository) · [sedish-fhir-pipeline](https://github.com/DIGI-UW/sedish-fhir-pipeline) | Schéma annoté du flux A |
| J11 | Flux B : DHIS2 | Étudier le flux ODK vers DHIS2 et le dhis2-mediator tanzanien (lecture seule). | [trace-odk-to-dhis2](https://github.com/jembi/trace-odk-to-dhis2) · [SoftmedTanzania](https://github.com/orgs/SoftmedTanzania/repositories) | Schéma annoté du flux B |
| J12 | Conception du flux B | Esquisser votre mediator Node.js : données d'entrée, transformation, destination DHIS2. Pas de mise en production. | Vos schémas de J10 et J11 | Spécification d'une page |
| J13 (week-end, 4 h) | Cas intégré | Option recommandée : déployer OpenHIM Platform (OpenHIM, HAPI FHIR, Kafka). Alternative si la machine est limitée : étudier l'architecture Botswana. | [Démarrage Platform](https://jembi.gitbook.io/openhim-platform/readme-1) · [Instant OpenHIE v2](https://github.com/openhie/instant-v2) · [HIE Botswana](https://github.com/B-TECHBW/hie-botswana) | Environnement intégré ou schéma commenté |
| J14 | Bilan | Schéma de votre architecture finale, checklist sécurité, liste des écarts et plan de la suite. | Section Sécurité de ce document | Schéma et liste des écarts |

Prévoyez de la marge à J13 : OpenHIM Platform utilise Docker Swarm et demande plus de ressources qu'un déploiement simple. La partie Python n'apparaît pas, car elle n'apporte rien à votre cas.

## Ressources de référence

La documentation de référence est openhim.org (série 8.0.x) ; une partie de ce qui circule en ligne est obsolète et doit être écartée.

| Catégorie | Ressource | URL |
| --- | --- | --- |
| Documentation | Site et docs OpenHIM | https://openhim.org/ |
| Documentation | Channels, clients, authentification, certificats | https://openhim.org/docs/configuration/channels/ |
| Code | Core | https://github.com/jembi/openhim-core-js |
| Code | Console | https://github.com/jembi/openhim-console |
| Code | Bibliothèque mediator Node.js | https://github.com/jembi/openhim-mediator-utils |
| Code | Mapping Mediator | https://github.com/jembi/openhim-mediator-mapping |
| Déploiement | OpenHIM Platform | https://jembi.gitbook.io/openhim-platform |
| Déploiement | Instant OpenHIE v2 | https://github.com/openhie/instant-v2 |
| Cours | OpenHIE Academy (101 en français) | https://academy.ohie.org/ |
| Communauté | OpenHIE Discourse, tag #openhim | https://discourse.ohie.org/ |
| Vidéo | Mapping Mediator Setup (vérifiée) | https://www.youtube.com/watch?v=I6NTXZvJxW0 |
| Vidéo | Introducing OpenHIM Platform (vérifiée) | https://www.youtube.com/watch?v=37MvrolxHto |
| Vidéo | Shareable patient summaries avec OpenHIM Platform (vérifiée, avancée) | https://www.youtube.com/watch?v=oMeAmTUvaK4 |
| Cas réel | Rwanda | https://ohie.org/impact-stories/creating-a-health-information-exchange-system-in-rwanda/ |
| Cas réel | Haïti (francophone) | https://portail.sisnu.net/ |

**À écarter :**

- `npm install -g openhim-core` : le paquet npm est figé depuis 7 ans.
- Les PDF de documentation 3.x et 4.x, et les paquets `apt` : ils décrivent Node v4.
- Instant OpenHIE v1 : abandonné au profit de la v2.
- Le tableau Node.js/MongoDB du README du core : incohérent. Utilisez les images Docker.
- `openhim-mediator-utils-py` (Python) : authentification dépréciée.

## Sécurité et gouvernance

Appliquez ces réflexes dès le premier jour : le journal des transactions d'OpenHIM peut stocker le corps des messages, donc des données identifiantes.

| Quand | Réflexe | Pourquoi |
| --- | --- | --- |
| J1 | Changer le mot de passe par défaut, épingler les versions | Les identifiants par défaut sont publics ; `latest` correspond à des builds non taguées |
| J2 à J3 | Un rôle par système, mutual TLS plutôt que Basic Auth, audit ATNA actif | Moindre privilège et traçabilité |
| J4 à J9 | Secrets dans des variables d'environnement, jamais dans le code ni dans Git | Évite les fuites de mots de passe et de clés |
| J9 à J13 | Données de test fictives uniquement | Les corps de messages sont conservés dans le journal |
| J14 | Sauvegarde MongoDB, export de la configuration, ports inutiles fermés | Récupération après incident |

En production, ajoutez :

- un certificat d'une autorité de confiance (ne pas redémarrer le serveur si la clé et le certificat ne correspondent pas) ;
- le routeur HTTP (port 5001) jamais exposé hors réseau interne ;
- l'accès au corps des messages limité par permissions, une durée de conservation définie et le stockage MongoDB chiffré ;
- une revue régulière de la matrice clients × rôles × channels ;
- une lecture des notes de release avant chaque mise à jour ;
- une vérification de conformité avec la loi nationale sur les données de santé : OpenHIM seul ne garantit pas la conformité.

## Checklist de démarrage

Ces huit actions couvrent le premier jour et les réflexes de suivi.

- [ ] Créer un compte OpenHIE Academy et lancer le cours 101 en français
- [ ] Copier le docker-compose officiel dans un dossier dédié
- [ ] Remplacer `latest` par des versions précises (core série 8.5.x, console 1.18.x) et les noter
- [ ] Lancer `docker-compose up -d`, ouvrir `https://localhost:8080/heartbeat` et accepter le certificat
- [ ] Se connecter à la console (`http://localhost:9000`) et changer le mot de passe root
- [ ] Créer client, rôle, channel et route, puis tester avec `curl` et lire la transaction
- [ ] Cloner `jembi/openhim-mediator-tutorial` pour J5
- [ ] Suivre le tag #openhim sur Discourse et les releases des dépôts core et console

**Question ouverte :** travaillez-vous en apprentissage pur ou sur un projet réel ? La réponse détermine le niveau d'exigence de la section Sécurité.

## Limites et points non vérifiés

Ces points sont à contrôler avant de vous y fier.

- **Dates de release.** GitHub affiche « 16 Sep » pour la v8.5.0 sans l'année. Le tag v8.5.1 n'est attesté que comme image Docker utilisée par PIH : vérifiez les tags disponibles sur Docker Hub.
- **Vidéos.** Les durées n'ont pas pu être vérifiées. Le titre de la vidéo Scaffold (`s-l60WMiZw8`) provient d'un résultat de recherche. Aucune vidéo officielle récente sur l'installation du core et de la console 8.x n'a été trouvée : suivez la documentation écrite.
- **Dépôts communautaires.** Botswana, Tanzanie, mherman22, DIGI-UW et Y-Note-SAS ne sont pas maintenus par Jembi. Vérifiez la date du dernier commit avant de réutiliser du code.
- **DHIS2.** Je n'ai pas trouvé de tutoriel officiel OpenHIM pour DHIS2. Le flux B repose sur la lecture de deux dépôts d'exemple, d'où la conception à J12 plutôt qu'un développement guidé.
- **Node.js.** Aucune ressource d'apprentissage du langage lui-même n'a été vérifiée dans ce travail.
- **Communication institutionnelle.** Les chiffres de déploiement cités par Jembi n'ont pas été vérifiés de façon indépendante.
- **Support.** Aucun Slack ni Google Group OpenHIM actif n'a été trouvé : Discourse est le canal officiel.
