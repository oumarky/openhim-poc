# Apprendre OpenHIM en 2026 : guide des meilleures ressources (documentation, tutoriels, vidéos, cas d'usage, sécurité)

Pour apprendre OpenHIM, commencez par la documentation officielle sur openhim.org (version 8.0.x), installez l'outil avec Docker, puis suivez les tutoriels « Scaffold Mediator » et « Orchestrator Mediator » de Jembi. Pour les déploiements complets de type OpenHIE, passez ensuite à OpenHIM Platform / Instant OpenHIE v2. Le projet est toujours maintenu par Jembi Health Systems.\[1\] En revanche, une partie importante des ressources disponibles en ligne (PDF 3.x/4.x, paquets apt/npm, Instant OpenHIE v1, tableau Node.js du README) est obsolète et doit être écartée.

## TL;DR

- **Le projet est actif mais sa documentation est inégale.** La dernière GitHub Release du cœur est la v8.5.0 de jembi/openhim-core-js, datée du 16 septembre, et une image v8.5.1 est déjà épinglée par des utilisateurs. La console est en v1.18.2 et une v2.0.0-alpha est en préparation. Le site openhim.org/docs (8.0.x) reste la référence, mais la page d'installation npm et le tableau Node/MongoDB du README sont datés.
- **Le parcours le plus efficace :** cours gratuit OpenHIE Academy 101 (disponible en français) → installation Docker (docker-compose officiel) → premier client et premier channel avec curl/Postman → mediator Node.js avec `openhim-mediator-utils` → cas complet avec OpenHIM Platform (recette CDR/MPI, HAPI FHIR, Kafka) ou avec un dépôt réel (Botswana, Tanzanie).
- **Les ressources en français sont rares mais existent.** On trouve les cours OpenHIE Academy 101 et 320 en français, ainsi que le portail SISNU d'Haïti qui expose OpenHIM comme couche d'interopérabilité. Il existe aussi des dépôts francophones de mediators openIMIS. La documentation technique OpenHIM, elle, n'existe qu'en anglais.

## Key Findings : état du projet en décembre 2026

| Élément | État vérifié | Ce que cela implique |
|---|---|---|
| OpenHIM Core (jembi/openhim-core-js) | Dernière GitHub Release : **v8.5.0**, marquée « Latest » et publiée par rcrichton le « 16 Sep 13:14 » (commit f451ea2 ; l'année n'apparaît pas sur la page, probablement 2025). Son changelog compare v8.4.3 à v8.5.0 et inclut les PR #1232, #1197 et #1233. Le dépôt a été mis à jour en avril 2026 selon la page de l'organisation Jembi.\[2\] | Projet maintenu. Visez la série 8.x. |
| Tag v8.5.1 | N'apparaît **pas** comme GitHub Release. Il est pourtant utilisé comme tag d'image Docker par PIH, dont la PR épingle « v8.5.1 and v1.18.2 instead of latest ».\[3\] | Épinglez une version précise plutôt que `latest`. Le tag `latest` correspond à des builds non taguées.\[3\] |
| OpenHIM Console (jembi/openhim-console) | **v1.18.2** marquée « Latest ». Une pré-version **v2.0.0-alpha** existe (micro-frontends, connexion Keycloak, portail d'apps).\[4\] | Apprenez sur la 1.18.x et surveillez la 2.0. |
| Node.js / MongoDB | Le README est incohérent : il liste Node 14.2x/15.x et MongoDB 3.6–4.2.\[5\] La PR #1242 « Upgrade Mongo to 6 and Node to 24 » est en cours, et sa fusion n'est pas confirmée.\[6\] | Pour apprendre, utilisez les images Docker officielles plutôt qu'une installation Node manuelle. |
| Paquet npm `openhim-core` | La page npm affiche « Latest version: 5.2.5, last published: 7 years ago » ; les autres dist-tags sont restés figés (5.0.0-rc.2 en next, 5.3.0-alpha.2 en alpha, 4.0.3-beta3 en beta). | **Obsolète** : n'utilisez pas `npm install -g openhim-core`. |
| Instant OpenHIE v1 | Abandonné : « Instant OpenHIE v1 has been discontinued in favour of Instant OpenHIE v2 ».\[7\] | Utilisez uniquement Instant OpenHIE v2 / OpenHIM Platform. |
| Support officiel | Le README du cœur indique « OpenHIM Support: Post your query on OpenHIE Discourse using the #openhim tag ».\[5\] | Discourse est le canal de support à privilégier. |

**Interprétation :** OpenHIM reste la technologie de référence de la couche d'interopérabilité (IOL) d'OpenHIE et elle est utilisée à l'échelle nationale.\[8\] La page GitHub Releases du cœur donne les dates sans les années : v8.0.0 (30 mai), v8.0.1 (12 juin), v8.1.1 (8 août), v8.2.0 (15 sept.), v8.3.0 (2 nov.), v8.4.0 (5 déc.), v8.4.2 (8 févr.) puis v8.5.0 (16 sept.). Le rythme a donc été soutenu sur la série 8.0 à 8.4, puis l'écart s'est allongé avant la v8.5.0. Pour un apprenant, le principal risque n'est pas l'abandon du projet. C'est de suivre un tutoriel ancien (Ubuntu apt, PDF 2016–2018, Node v4) qui ne fonctionne plus.

---

## 1. Documentation officielle

### Site et documentation openhim.org (référence, version 8.0.x)

| Ressource | Contenu | URL |
|---|---|---|
| Page d'accueil OpenHIM | Présentation : reverse proxy, journalisation, mutual TLS / basic auth, dépôt d'audit ATNA, licence MPL-2.0\[1\] | https://openhim.org/ |
| About the OpenHIM | Définition de la couche d'interopérabilité et rôle dans OpenHIE\[8\] | https://openhim.org/docs/introduction/about/ |
| Key Components | Core, console, channels, routes, clients, rôles, permissions\[9\] | https://openhim.org/docs/introduction/key-components/ |
| Prérequis (Docker) | docker-compose officiel (mongo, openhim-core, openhim-console)\[10\] | http://openhim.org/docs/getting-started/prerequisites/ |
| Installation Docker | `docker-compose up -d`, première connexion, acceptation du certificat auto-signé, `/heartbeat`\[11\] | https://openhim.org/docs/getting-started/install/ |
| Configuration initiale | Création d'un client et d'un channel (exemple de route vers www.hl7.org) \[12\] | http://openhim.org/docs/getting-started/configuration/ |
| Installation manuelle | Archives zip des releases GitHub, configuration via `default.json` / variables d'environnement\[13\] | https://openhim.org/docs/installation/manual/ |
| Installation « NPM » (branche next) | Installation de la console depuis l'archive tar.gz\[14\] | https://openhim.org/docs/next/installation/npm/ |
| Channels | URL pattern (regex), allowed roles and clients, priorité, routes HTTP ou Kafka\[15\] | https://openhim.org/docs/configuration/channels/ |
| Clients | Client ID, domaine (doit correspondre au CN du certificat), rôles\[16\] | https://openhim.org/docs/configuration/clients/ |
| Authentification | JWT, Custom Token, Mutual TLS (activé par défaut), Basic Auth, exemple curl\[17\] | http://openhim.org/docs/configuration/authentication/ |
| Certificats | Keystore, certificat serveur, certificats clients de confiance\[18\] | https://openhim.org/docs/configuration/certificates/ |
| Certificates & Keystore (guide utilisateur) | Génération de certificat serveur, avertissement sur les paires clé/certificat\[19\] | http://openhim.org/docs/user-guide/certificates-keystore/ |
| Auditing (ATNA) | Serveurs d'audit UDP/TLS/TCP, formats RFC3881/DICOM, événements d'audit\[20\] | https://openhim.org/docs/user-guide/auditing/ |
| Mediators (guide utilisateur) | Principe des mediators, installation, convention de nommage « openhim-mediator »\[21\] | https://openhim.org/docs/user-guide/mediators/ |
| Polling channels | Tâches planifiées (déclenchement GET `/trigger`)\[22\] | https://openhim.org/docs/next/user-guide/polling-channels/ |
| Conception détaillée | Routage, route primaire, authentification PKI/mutual TLS, autorisation\[23\] | https://openhim.org/docs/dev-guide/design-details/ |
| Environnement de développement | Clonage et lancement du core et de la console en local\[24\] | http://openhim.org/docs/dev-guide/openhim-development/ |
| API REST | Introduction à l'API et exemple « Create Audit »\[25\] | https://openhim.org/docs/api/introduction/welcome/ et http://openhim.org/docs/api/audits/create/ |

Le menu du guide utilisateur comporte aussi des pages « Adding Users », « Transaction List », « Alerting and reports », « Sample disaster recovery procedure » et « OpenHIM Core versioning and compatibility ».\[23\] Elles sont accessibles depuis la barre latérale des pages ci-dessus.

### Dépôts GitHub officiels (Jembi)

| Dépôt | Rôle | URL |
|---|---|---|
| openhim-core-js | Cœur (Node.js/MongoDB), README, docker-compose | https://github.com/jembi/openhim-core-js |
| Releases du core | Notes de version (v8.5.0, v8.4.x, v8.1.1 avec l'exporteur Prometheus « by @rcrichton in #1200 », v8.3.0 avec le statut « Pending Async » et un correctif de relance des transactions…) | https://github.com/jembi/openhim-core-js/releases |
| openhim-console | Console d'administration : channels, transactions, clients, sécurité, import/export\[26\] | https://github.com/jembi/openhim-console |
| Releases de la console | v1.18.2, pré-version 2.0.0-alpha\[4\] | https://github.com/jembi/openhim-console/releases |
| README de la console | Installation Docker, contournement du certificat auto-signé (`/authenticate/root@openhim.org`) | https://github.com/jembi/openhim-console/blob/master/README.md |
| openhim-mediator-utils (Node.js) | `registerMediator`, `activateHeartbeat`, `fetchConfig`\[27\]\[28\] | https://github.com/jembi/openhim-mediator-utils et https://www.npmjs.com/package/openhim-mediator-utils |
| openhim-mediator-engine-java | Moteur Java (Akka) pour écrire des mediators\[29\] | https://github.com/jembi/openhim-mediator-engine-java |
| openhim-mediator-mapping | Mediator de mapping, validation et orchestration sans code\[30\] | https://github.com/jembi/openhim-mediator-mapping (docs : https://jembi.github.io/openhim-mediator-mapping/docs/gettingStarted/setup/) |
| jembi/platform | OpenHIM Platform : paquets HIE (OpenHIM, HAPI FHIR, Kafka, MPI…)\[31\] | https://github.com/jembi/platform |

**Point d'attention sur `openhim-mediator-utils` :** le README GitHub indique que les versions ≥ 1.0.0 sont « Compatible with OpenHIM versions > v7.2.1 » (format ESM). La page npm affiche pourtant 0.4.0 comme dernière version publiée « 3 years ago ».\[27\]\[28\] Vérifiez quelle version vous installez avant d'adapter un tutoriel.

### Documentation OpenHIM Platform / Instant OpenHIE v2

- OpenHIM Platform, vue d'ensemble : https://jembi.gitbook.io/openhim-platform \[32\]
- Getting Started (Docker Swarm, `instant package init --name interoperability-layer-openhim ...`) : https://jembi.gitbook.io/openhim-platform/readme-1 \[33\]
- Architecture (séparation des données démographiques vers le MPI et des données cliniques vers le FHIR store, Kafka) : https://jembi.gitbook.io/openhim-platform/architecture \[34\]
- Instant OpenHIE v2 (CLI Go, Docker Swarm uniquement) : https://github.com/openhie/instant-v2 \[35\]
- Référence CLI : https://jembi.gitbook.io/instant-v2/getting-started/cli \[36\]
- Concept de « packages » : https://jembi.gitbook.io/instant-v2/package/what-are-packages \[37\]

### Ressources officielles obsolètes (à lire seulement pour l'historique)

- PDF « OpenHIM Documentation » v3.2.1 (2016), v3.4.2 (2017) et v4.0.5 (2018), par exemple https://openhim.org/resources/openhim-v4.0.5.pdf. Ils décrivent `apt-get install openhim-core-js`, Node v4 et le dépôt `openhim-common`.\[38\]\[39\] Les tutoriels Java avec Yeoman qu'ils contiennent restent utiles pour comprendre les concepts.\[38\]
- jembi/openhim-legacy (version Java/MySQL/OpenLDAP d'origine, développée pour le Rwanda) : https://github.com/jembi/openhim-legacy \[40\]
- jembi/openhim-webui : https://github.com/jembi/openhim-webui \[41\]
- jembi/openhim-docker (dernière release console-v1.12.0 en 2017) : https://github.com/jembi/openhim-docker \[42\]
- Instant OpenHIE v1 (abandonné) : https://github.com/openhie/instant \[7\]

---

## 2. Tutoriels pas à pas (par niveau)

| # | Tutoriel | Niveau | Ce que vous apprenez | URL |
|---|---|---|---|---|
| 1 | Prérequis et installation Docker | Débutant | Lancer MongoDB, le core et la console, changer le mot de passe root, vérifier `/heartbeat`\[10\]\[11\] | http://openhim.org/docs/getting-started/prerequisites/ puis https://openhim.org/docs/getting-started/install/ |
| 2 | Configuration : premier client et premier channel | Débutant | Créer un client et un channel avec une route, puis le tester\[12\] | http://openhim.org/docs/getting-started/configuration/ |
| 3 | Test avec curl (Basic Auth) | Débutant | Requête `curl` vers `https://localhost:5000/...` avec en-tête Basic\[17\] | http://openhim.org/docs/configuration/authentication/ |
| 4 | Installation manuelle (zip des releases) | Intermédiaire | Déploiement hors Docker, fichiers de configuration par environnement\[13\] | https://openhim.org/docs/installation/manual/ |
| 5 | Building a Basic (Scaffold) Mediator, Node.js | Intermédiaire | Express et `openhim-mediator-utils` : enregistrement, heartbeat, configuration distante, channel par défaut\[43\] | https://openhim.org/docs/tutorial/mediators/basic-scaffold/ |
| 6 | Scaffold mediator sous Docker (dépôt tutoriel) | Intermédiaire | Réseau Docker `tutorial_openhim`, build et run du conteneur mediator\[44\] | https://github.com/jembi/openhim-mediator-tutorial/blob/master/1_Scaffold_OpenHIM_Mediator.md |
| 7 | Building a basic Orchestrator Mediator | Intermédiaire / avancé | Orchestration de plusieurs appels et agrégation des réponses\[45\] | https://openhim.org/docs/tutorial/mediators/orchestrator/ |
| 8 | Mediator Java (moteur Akka) | Avancé | `MediatorConfig`, `mediator-registration-info.json`, acteurs\[29\] | https://github.com/jembi/openhim-mediator-engine-java |
| 9 | Mediator Python | Avancé | Bibliothèque communautaire de-laz/openhim-mediator-utils-py (visible sur https://github.com/topics/openhie), exemples Django/FHIR R4 pour openIMIS\[46\]\[47\] | https://openimis.atlassian.net/wiki/spaces/OP/pages/2170486900/Integration+of+openIMIS+FHIR_R4+to+openHIM |
| 10 | Mapping Mediator (sans code) | Intermédiaire | Replica set MongoDB, enregistrement auprès d'OpenHIM, mapping de messages\[48\] | https://jembi.github.io/openhim-mediator-mapping/docs/gettingStarted/setup/ |
| 11 | OpenHIM Platform Quick Start | Avancé | Docker Swarm, paquets OpenHIM et Kafka, recettes\[33\] | https://jembi.gitbook.io/openhim-platform/readme-1 |
| 12 | Polling channels | Intermédiaire | Déclenchement planifié de systèmes externes\[22\] | https://openhim.org/docs/next/user-guide/polling-channels/ |

**Pièges connus à anticiper :**
- **Certificat auto-signé.** La console ne peut pas se connecter tant que le navigateur n'a pas accepté le certificat de l'API (port 8080).\[11\] Le README de la console donne la marche à suivre.\[49\]
- **Ports par défaut.** 5000 pour le routeur HTTPS, 5001 pour le routeur HTTP, 8080 pour l'API et 9000 pour la console. Le dépôt ODK→DHIS2 de Jembi utilise par exemple un port API 8888, ce qui montre que ces valeurs varient selon les compose files.\[50\]
- **Mediators Python.** Une PR de Y-Note-SAS explique que la bibliothèque `openhim-mediator-utils-py` « utilise l'authentification token dépréciée, qui exige un champ salt ». Seul root@openhim.org disposait de ce champ, ce qui provoquait des échecs d'enregistrement. Leur correctif est passé à l'authentification Basic.\[51\]

---

## 3. Vidéos

Aucune durée n'a pu être vérifiée, car les pages YouTube n'étaient pas accessibles pendant la recherche. Les titres marqués « vérifié » ont été confirmés par les résultats de recherche.

| Titre | Auteur / chaîne | Année | Niveau | URL |
|---|---|---|---|---|
| OpenHIM Mapping Mediator Setup Tutorial (vérifié) : installation complète avec replica set MongoDB, OpenHIM et Mapping Mediator\[52\] | Jembi Health Systems, annoncé sur OpenHIE Discourse par Matt Dickie\[30\]\[53\]\[54\] | 2021 | Intermédiaire | https://www.youtube.com/watch?v=I6NTXZvJxW0 |
| OpenHIM Mediator Bootstrap Scaffold Tutorial Using Docker (titre issu du résultat de recherche, non confirmé sur YouTube)\[55\] | Jembi (vidéo liée depuis le tutoriel « Scaffold Mediator ») | non vérifiée (vers 2020–2021) | Intermédiaire | https://www.youtube.com/watch?v=s-l60WMiZw8 |
| Introducing OpenHIM Platform (vérifié)\[56\] | Probablement Jembi ; la description renvoie vers jembi.gitbook.io/openhim-platform\[56\] | non vérifiée | Débutant (vision d'ensemble) | https://www.youtube.com/watch?v=37MvrolxHto |
| Exploring shareable patient summaries - powered by OpenHIM Platform (vérifié)\[57\] | Africa-Asia Digital Health Knowledge Exchange / AeHIN Hour, intervenant Ryan Crichton (Jembi)\[58\] | 2024 (AeHIN Hour #326, 20 nov. 2024)\[58\] | Avancé (IPS, FHIR) | https://www.youtube.com/watch?v=oMeAmTUvaK4 |
| Introduction to the OpenHIE Interoperability Layer and OpenHIM (titre tel que listé par AeHIN)\[58\] | AeHIN Hour #82, avec Carl Fourie, Philip Zuniga et Ryan Crichton\[58\] | 2017 (17 mai 2017)\[58\] | Débutant (concepts), contenu ancien | https://www.youtube.com/watch?v=LJcx_2f-DvY |

**Autres formations audiovisuelles :**
- OpenHIE Academy, cours « Instant OpenHIE » : série de vidéos sur les fondamentaux et un paquet modèle, également publiée sur la chaîne YouTube OpenHIE.\[59\] https://academy.ohie.org/?sfwd-courses=instant-openhie
- OpenHIE Academy, série « Digital Square on FHIR® », qui inclut le webinaire « Building on FHIR®: OpenHIM Covid-19 Data Exchange »\[60\] : https://academy.ohie.org/?sfwd-courses=digital-square-on-fhir-fhir-101-refresher
- Webinaire BID Learning Network « Introduction to OpenHIE and Interoperability for National Information Systems » (Chris Seebregts, Carl Fourie ; ancien)\[61\] : http://bidinitiative.org/resource-library/posts/webinar-introduction-to-openhie-and-interoperability-for-national-information-systems/
- Démonstration ODK → OpenHIM → DHIS2 : le README du dépôt jembi/trace-odk-to-dhis2 renvoie vers une vidéo YouTube.\[50\] https://github.com/jembi/trace-odk-to-dhis2

**Constat :** il n'existe pas de vidéo officielle récente et vérifiée consacrée à l'installation du core et de la console 8.x. Pour cette étape, la documentation écrite Docker est plus fiable que les vidéos.

---

## 4. Exemples et cas d'usage réels

### Implémentations nationales

| Pays / projet | Rôle d'OpenHIM | Source |
|---|---|---|
| **Rwanda (RHIE)** | Berceau historique d'OpenHIM : une première architecture HIM a été déployée en 2012 dans le district de Rwamagana, et OpenHIM est aujourd'hui l'IOL entre OpenMRS, LabWare, NIDA et DHIS2.\[62\]\[63\] Le document OpenHIE indique « Total Facilities targeted: 197, Total facilities deployed:150 ».\[64\] D'après un billet de Jembi (Zane Dickens, 13 mars 2025), le « fourth Rwanda Hackathon, held in Kigali in 2024 », organisé avec le ministère de la Santé, CDC HQ et Rwanda UCSF, a porté sur un « full FHIR workflow for lab orders and results » entre le DME et le VLSM et sur l'amélioration du « Rwanda's OpenHIM Operational Dashboard » ; deux spécialistes de QT System y ont été formés. | https://ohie.org/impact-stories/creating-a-health-information-exchange-system-in-rwanda/ ; https://ohie.org/wp-content/uploads/2024/08/RawandaHealthExchangeArchitecture.pdf ; https://www.jembi.org/post/capacity-building-rwanda-s-health-information-exchange |
| Thèse fondatrice (Ryan Crichton, 2015) | Architecture et implémentation de référence du HIM au Rwanda\[65\] | https://www.cair.org.za/sites/default/files/2019-08/thesis-ryan-11-03-2015-FINALv3_2.pdf |
| **Tanzanie (Tanzania HIM)** | IOL national. De nombreux mediators Java open source relient le registre clients NHCR, le registre des établissements (HFR), DHIS2, eLMIS, HRHIS et la chaîne d'approvisionnement.\[66\]\[67\]\[68\] | https://github.com/orgs/SoftmedTanzania/repositories ; https://github.com/SoftmedTanzania/nhcr-mediator ; https://www.bmz-digital.global/wp-content/uploads/2024/10/TANZANIA-Health-Data-Ecosystem-Mapping-DIPC.pdf |
| **Botswana** | Implémentation de référence d'un HIE OpenHIE avec OpenHIM, OpenCR, un SHR HAPI FHIR, un convertisseur FHIR↔HL7v2 et Kafka, tout en docker-compose\[69\] | https://github.com/B-TECHBW/hie-botswana |
| Afrique (plusieurs pays) | D'après Jembi, déployé dans les HIE nationaux de l'Ouganda, du Rwanda, de la Tanzanie, du Zimbabwe, du Botswana et du Lesotho ; plateforme utilisée pour SatuSehat (Indonésie), le Central Data Repository (Éthiopie) et le NEHR (Sri Lanka).\[31\] Il s'agit de communication institutionnelle de Jembi. | https://www.jembi.org/post/openhim-revolutionizing-global-health-through-improved-health-information-exchange |
| Registre des projets OpenHIE | « Field Notes » : Zimbabwe, Kenya (transfrontalier, OpenHIM et SHR HAPI FHIR), Indonésie (OpenHIM comme convertisseur FHIR générique), Mozambique, etc.\[70\] | https://wiki.ohie.org/display/CP/Field+Notes+-+Projects+we+are+hearing+about |
| **Haïti (francophone)** | Le portail SISNU affiche « Canal d'Interopérabilité - OpenHIM » et explique que chaque information « voyage à travers la couche d'interopérabilité (OpenHIM) vers les systèmes concernés » (DHIS2, registre des établissements, FHIR).\[71\] | https://portail.sisnu.net/ |

### Intégrations par composant OpenHIE

- **Client Registry / MPI.** OpenCR peut fonctionner comme mediator OpenHIM. La documentation précise que « The central application should be run as a mediator registered in OpenHIM ».\[72\]\[73\] Voir https://intrahealth.github.io/client-registry/admin/configuration/. \[72\] Un exemple OpenELIS ↔ OpenCR via OpenHIM (GSoC 2024) est disponible ici : https://medium.com/@hermanmuhereza22/gsoc-2024-integrating-openelis-with-a-fhir-based-open-client-registry-final-presentation-7413d9b995a3. \[74\] Pour l'historique, l'intégration OpenEMPI (PIX/PDQ HL7v2) avec OpenMRS est archivée ici : https://openmrs.atlassian.net/wiki/spaces/Archives/pages/25463494/Integration+with+a+Master+Patient+Index \[75\]
- **Shared Health Record / HAPI FHIR.** Le dépôt https://github.com/mherman22/openmrs-clinical-data-repository montre deux OpenMRS synchronisés via un MPI et un SHR, orchestrés par OpenHIM.\[76\] Le dépôt DIGI-UW/sedish-fhir-pipeline pousse des bundles FHIR vers un channel OpenHIM qui route les ressources Patient vers OpenCR et les données cliniques vers le SHR : https://github.com/DIGI-UW/sedish-fhir-pipeline \[77\]
- **DHIS2.** Exemple ODK → OpenHIM → DHIS2 : https://github.com/jembi/trace-odk-to-dhis2. Pour la Tanzanie, voir le dhis2-mediator dans l'organisation SoftmedTanzania.\[50\]\[68\]
- **Immunisation / FHIR.** Paquet Instant OpenHIE pour la COVID-19, avec le Mapping Mediator, un client registry et HAPI FHIR : https://github.com/jembi/covid19-immunization-tracking-package \[78\]
- **Assurance maladie (openIMIS).** Mediators Python et Django FHIR R4 : https://openimis.atlassian.net/wiki/spaces/OP/pages/2170486900/Integration+of+openIMIS+FHIR_R4+to+openHIM \[46\] ; https://github.com/ahoazure/openhim-openimis-payment-orchestration-mediators \[46\]\[79\]
- **Déploiement « clé en main ».** Les recettes d'OpenHIM Platform (Central Data Repository avec ou sans data warehouse, MPI) sont dans https://github.com/jembi/platform. L'article de Jembi les présente ici : https://www.jembi.org/post/instant-openhie-simplifying-health-information-exchange-deployment \[80\]\[81\]
- **Terminology Service / Health Worker Registry.** Le RHIE rwandais en comporte selon les Field Notes OpenHIE,\[82\] mais je n'ai pas trouvé de dépôt d'exemple public dédié à leur intégration avec OpenHIM. Pour ces composants, appuyez-vous sur le cours OpenHIE Academy 445 « Using and Implementing Terminology ».\[83\]

---

## 5. Communauté et support

| Canal | Usage | URL |
|---|---|---|
| **OpenHIE Discourse** (canal officiel, tag #openhim) | Questions techniques, annonces de tutoriels | https://discourse.ohie.org/ |
| Catégorie Education de Discourse | Fils « Error on installing OpenHIM », « Using OpenHIM as a middleware between LIS and instruments », « OpenHIM Support »\[84\] | https://discourse.ohie.org/c/education/16 |
| Fil « Dockerized OpenHIM Mediators » | Retours d'expérience sur Docker et Ansible\[53\] | https://discourse.ohie.org/t/dockerized-openhim-mediators/2224 |
| Issues GitHub | Bugs et évolutions du core et de la console | https://github.com/jembi/openhim-core-js et https://github.com/jembi/openhim-console |
| Wiki OpenHIE | Projets, hackathons (par exemple « OpenHIM Mediator Development 101 » en 2019)\[85\] | https://wiki.ohie.org/spaces/DR/pages/41943203/2019+OpenHIE+Hackonnect-a-thon |
| OpenHIE Academy | Cours gratuits et certification « Foundations »\[83\]\[86\] | https://academy.ohie.org/ |
| Spécification de l'architecture OpenHIE | Rôle de l'IOL et des registres | https://ohie.org/architecture-specification/ |

Je n'ai pas trouvé de Slack ni de Google Group OpenHIM actif et vérifiable en 2026. Les anciens Google Groups ont été remplacés par Discourse, qui est le canal indiqué dans le README officiel.

---

## 6. Ressources en français

Il n'existe **pas de documentation technique OpenHIM officielle en français**. Ce qui existe :
- **OpenHIE Academy (gratuit)** : « 101 – Introduction à l'EIS : Fondements de l'échange d'informations sanitaires (v2) » et « 320 – Gestion de l'identité », en français, depuis https://academy.ohie.org/. \[83\] C'est le meilleur point d'entrée conceptuel francophone.
- **Portail SISNU (Haïti)**, cas réel francophone qui présente le flux OpenHIM : https://portail.sisnu.net/ \[71\]
- **Y-Note-SAS / openimis_django_openhim_mediators**, dépôt avec des PR rédigées en français sur l'authentification des mediators Python auprès du core\[51\] : https://github.com/Y-Note-SAS/openimis_django_openhim_mediators/pull/1
- Pour le contexte français (HL7 France, IHE France, CI-SIS), utile si vous travaillez en France plutôt que dans un contexte OpenHIE : Interop'Santé, https://www.interopsante.org/ \[87\]

**Conseil :** utilisez la traduction automatique du navigateur sur openhim.org, mais gardez les termes techniques en anglais (channel, route, client, mediator, orchestrator). C'est le vocabulaire de la console et de Discourse.

---

## 7. Parcours d'apprentissage recommandé

### Étapes (du débutant à l'avancé)

1. **Concepts (2–4 h, débutant).** Suivez le cours OpenHIE Academy 101 (FR), puis lisez « About the OpenHIM » et « Key Components ». Vous devez retenir quatre notions : la couche d'interopérabilité, la différence entre client et utilisateur, le channel avec ses routes, et le mediator.
2. **Installation (1–2 h, débutant).** Installez OpenHIM avec le docker-compose officiel, en épinglant `jembi/openhim-core:v8.5.x` et `jembi/openhim-console:v1.18.2` plutôt que `latest`. Changez le mot de passe root.
3. **Premier channel (1–2 h, débutant).** Créez un client (Basic Auth), un rôle, un channel (URL pattern `^/test$`) et une route vers un service HTTP de test. Envoyez une requête avec curl ou Postman, puis inspectez la transaction dans la console.
4. **Sécurité de base (2 h, intermédiaire).** Passez le client en mutual TLS, générez ou importez les certificats et activez l'audit ATNA.
5. **Premier mediator (4–8 h, intermédiaire).** Suivez le tutoriel Scaffold Mediator en Node.js (avec sa vidéo), puis le tutoriel Orchestrator. Si votre équipe travaille en Java, utilisez l'engine Java ; si elle travaille en Python, lisez d'abord le piège d'authentification décrit plus haut.
6. **Transformation sans code (4 h, intermédiaire).** Mettez en place le Mapping Mediator avec sa vidéo.
7. **Cas d'usage complet (1–3 jours, avancé).** Déployez OpenHIM Platform (recette CDR ou MPI) avec Instant OpenHIE v2, ou reproduisez l'architecture Botswana (OpenCR + SHR HAPI FHIR + convertisseur HL7v2).
8. **Production (avancé).** Préparez la sauvegarde et la restauration MongoDB, la supervision (exporteur Prometheus, arrivé dans la v8.1.1 du core selon les notes de version GitHub : « Prometheus exporter for OpenHIM by @rcrichton in #1200 »), l'épinglage des versions, puis une revue de sécurité (section 8).

### Checklist à faire immédiatement

- [ ] Créer un compte OpenHIE (utilisable sur l'Academy, Discourse et le wiki) et lancer le cours 101 en français.
- [ ] Installer Docker et Docker Compose, puis copier le docker-compose de la page « Prerequisites ».
- [ ] Remplacer `latest` par des tags précis (core v8.5.x, console v1.18.2) et noter les versions installées.
- [ ] Lancer `docker-compose up -d`, ouvrir `https://localhost:8080/heartbeat`, accepter le certificat, puis se connecter à la console sur `http://localhost:9000`.
- [ ] Changer immédiatement le mot de passe `root@openhim.org` / `openhim-password`.\[49\]
- [ ] Créer le client, le rôle, le channel et la route, puis faire un `curl` en Basic Auth sur le port 5001 ou 5000 et vérifier la transaction.
- [ ] Cloner `jembi/openhim-mediator-tutorial` et faire tourner le scaffold mediator.
- [ ] Suivre le tag #openhim sur Discourse et activer les notifications « Releases » des dépôts core et console.

### Tableau récapitulatif

| Ressource | Type | Niveau | Langue | URL |
|---|---|---|---|---|
| OpenHIE Academy 101 (v2) | Cours en ligne | Débutant | FR / EN / ES | https://academy.ohie.org/ |
| About the OpenHIM | Documentation | Débutant | EN | https://openhim.org/docs/introduction/about/ |
| Key Components | Documentation | Débutant | EN | https://openhim.org/docs/introduction/key-components/ |
| Installation Docker | Tutoriel | Débutant | EN | https://openhim.org/docs/getting-started/install/ |
| Configuration client / channel | Tutoriel | Débutant | EN | http://openhim.org/docs/getting-started/configuration/ |
| Authentification (curl) | Documentation | Débutant / intermédiaire | EN | http://openhim.org/docs/configuration/authentication/ |
| Certificats | Documentation | Intermédiaire | EN | https://openhim.org/docs/configuration/certificates/ |
| Auditing ATNA | Documentation | Intermédiaire | EN | https://openhim.org/docs/user-guide/auditing/ |
| Scaffold Mediator (Node.js) | Tutoriel | Intermédiaire | EN | https://openhim.org/docs/tutorial/mediators/basic-scaffold/ |
| Vidéo Scaffold Mediator Docker | Vidéo | Intermédiaire | EN | https://www.youtube.com/watch?v=s-l60WMiZw8 |
| Orchestrator Mediator | Tutoriel | Intermédiaire / avancé | EN | https://openhim.org/docs/tutorial/mediators/orchestrator/ |
| Mediator Engine Java | Dépôt de code | Avancé | EN | https://github.com/jembi/openhim-mediator-engine-java |
| Mapping Mediator + vidéo | Docs + vidéo | Intermédiaire | EN | https://jembi.github.io/openhim-mediator-mapping/docs/gettingStarted/setup/ ; https://www.youtube.com/watch?v=I6NTXZvJxW0 |
| OpenHIM Platform | Docs + vidéo | Avancé | EN | https://jembi.gitbook.io/openhim-platform ; https://www.youtube.com/watch?v=37MvrolxHto |
| Instant OpenHIE v2 | Outil + docs | Avancé | EN | https://github.com/openhie/instant-v2 |
| HIE Botswana | Exemple complet | Avancé | EN | https://github.com/B-TECHBW/hie-botswana |
| Mediators Tanzanie | Exemples Java | Avancé | EN | https://github.com/orgs/SoftmedTanzania/repositories |
| OpenCR comme mediator | Documentation | Avancé | EN | https://intrahealth.github.io/client-registry/admin/configuration/ |
| Rwanda RHIE | Étude de cas | Tous niveaux | EN | https://ohie.org/impact-stories/creating-a-health-information-exchange-system-in-rwanda/ |
| SISNU Haïti | Cas réel | Tous niveaux | FR | https://portail.sisnu.net/ |
| Vidéo IPS / OpenHIM Platform | Vidéo | Avancé | EN | https://www.youtube.com/watch?v=oMeAmTUvaK4 |
| OpenHIE Discourse | Communauté | Tous niveaux | EN | https://discourse.ohie.org/ |

---

## 8. Sécurité et gouvernance des données de santé à intégrer dès l'apprentissage

1. **TLS partout.** Le certificat auto-signé n'est acceptable qu'en local. En production, chargez un certificat émis par une autorité de certification. La documentation recommande d'acheter un certificat auprès d'une CA de confiance. Elle avertit aussi qu'il ne faut **pas** redémarrer le serveur si la clé et le certificat chargés ne correspondent pas, faute de quoi le serveur ne démarre plus.\[19\] Ne laissez pas le routeur HTTP (5001) exposé hors d'un réseau interne.
2. **Authentification des clients.** Préférez le mutual TLS, activé par défaut, ou JWT à la Basic Auth. Le domaine du client doit correspondre au CN de son certificat.\[16\] Un client correspond à un système et un certificat ; un utilisateur correspond à une personne.\[88\]
3. **Rôles et moindre privilège.** Restreignez chaque channel avec « Allowed roles and clients » et revoyez régulièrement la matrice clients × rôles × channels, en particulier après chaque changement d'intégration.\[89\] Gérez séparément les permissions des utilisateurs de la console, comme la visualisation ou la relance des transactions et l'accès au corps des messages.
4. **Journalisation et audit.** Activez le dépôt d'audit ATNA (UDP/TLS/TCP) ou envoyez les événements vers un dépôt externe. OpenHIM génère des événements au démarrage, à l'arrêt et à l'authentification des utilisateurs.\[20\] Surveillez aussi les nouveaux certificats, les modifications de channels et les échecs d'authentification.\[89\]
5. **Confidentialité des patients.** Le journal des transactions d'OpenHIM peut stocker les corps des requêtes et des réponses, donc des données identifiantes.\[5\] Limitez qui peut les consulter, définissez une durée de conservation et chiffrez le stockage MongoDB. L'architecture d'OpenHIM Platform sépare volontairement les données personnelles (MPI) des données cliniques (FHIR store), et la documentation la présente comme une mesure de sécurité.\[34\]
6. **Durcissement des composants voisins.** Le guide de sécurité d'OpenCR est un bon modèle : fermer les ports externes, désactiver l'interface de test HAPI FHIR, traquer les mots de passe par défaut (OpenHIM core et console, HAPI, Elasticsearch, Postgres).\[73\] https://intrahealth.github.io/client-registry/admin/security/
7. **Sauvegardes.** Sauvegardez MongoDB (configuration, clients, channels, certificats, transactions) et exportez régulièrement la configuration depuis la console (fonction import/export).\[90\] Testez la restauration en suivant la page « Sample disaster recovery procedure » du guide utilisateur.
8. **Versions à jour.** Épinglez les versions, lisez les notes de release avant chaque mise à jour et suivez la migration vers des versions supportées de Node.js et MongoDB (PR #1242 : Node 24 / MongoDB 6). D'après les « MongoDB Software Lifecycle Schedules » publiés par MongoDB, la version 4.0, utilisée dans les anciens compose files, est sortie en juin 2018 et a atteint sa fin de vie le 30 avril 2022.
9. **Cadre réglementaire.** OpenHIM n'assure pas à lui seul la conformité. Croisez votre configuration avec la loi nationale sur la protection des données de santé (par exemple le RGPD et le CI-SIS en France, ou la politique de sécurité des données citée dans la stratégie e-santé du Rwanda).\[91\]\[92\]

---

## Caveats

- **Dates des releases.** GitHub affiche « 16 Sep » pour la v8.5.0 sans indiquer l'année ; 2025 est une déduction probable, pas une certitude. La v8.5.1 n'est attestée que comme tag d'image Docker, via une PR de PIH.
- **Vidéos.** Les durées et plusieurs années de publication n'ont pas pu être vérifiées. Le titre exact de la vidéo s-l60WMiZw8 provient d'un résultat de recherche. Je n'ai pas trouvé de vidéo officielle récente sur l'installation du core et de la console 8.x.
- **Chiffres d'impact.** Les chiffres de déploiement cités par Jembi (pays, SatuSehat, etc.) relèvent de la communication institutionnelle et n'ont pas été vérifiés de façon indépendante.
- **Dépôts communautaires.** Les dépôts tiers (Tanzanie, Botswana, mherman22, DIGI-UW, Y-Note-SAS) sont des exemples réels mais ne sont pas maintenus par Jembi. Vérifiez la date du dernier commit avant de les réutiliser.
- **Slack et Google Groups.** Je n'ai trouvé aucun canal Slack ou Google Group OpenHIM actif et vérifiable. Discourse est le canal officiel.

## Sources

1. [OpenHIM](https://openhim.org/)
2. [Jembi Health Systems NPC · GitHub](https://github.com/jembi)
3. [TASKS-596: OpenHIM over plain HTTP inside the Docker network; publish only what's used by mseaton · Pull Request #51 · PIH/openmrs-contrib-distro-tools · GitHub](https://github.com/PIH/openmrs-contrib-distro-tools/pull/51)
4. [Releases · jembi/openhim-console · GitHub](https://github.com/jembi/openhim-console/releases)
5. [GitHub - jembi/openhim-core-js: The Open Health Information Mediator core component. OpenHIM Support: Post your query on OpenHIE Discourse using the #openhim tag https://discourse.ohie.org/ · GitHub](https://github.com/jembi/openhim-core-js)
6. [Upgrade Mongo to 6 and Node to 24; add InfraScan IaC scanning](https://github.com/jembi/openhim-core-js/pull/1242)
7. [GitHub - openhie/instant: Instant OpenHIE - see docs here: · GitHub](https://github.com/openhie/instant)
8. [About the OpenHIM](https://openhim.org/docs/introduction/about/)
9. [Key Components and What They Do](https://openhim.org/docs/introduction/key-components/)
10. [Prerequisites](http://openhim.org/docs/getting-started/prerequisites/)
11. [Install OpenHIM](https://openhim.org/docs/getting-started/install/)
12. [Configuration](http://openhim.org/docs/getting-started/configuration/)
13. [Install Manually](https://openhim.org/docs/installation/manual/)
14. [Install via NPM](https://openhim.org/docs/next/installation/npm/)
15. [Channels](https://openhim.org/docs/configuration/channels/)
16. [Clients](https://openhim.org/docs/configuration/clients/)
17. [Authentication](http://openhim.org/docs/configuration/authentication/)
18. [Certificates](https://openhim.org/docs/configuration/certificates/)
19. [Certificates & Keystore](http://openhim.org/docs/user-guide/certificates-keystore/)
20. [Auditing](https://openhim.org/docs/user-guide/auditing/)
21. [Mediators](https://openhim.org/docs/user-guide/mediators/)
22. [Polling Channels (scheduled tasks)](https://openhim.org/docs/next/user-guide/polling-channels/)
23. [Detailed design using Node.js](https://openhim.org/docs/dev-guide/design-details/)
24. [Getting started with OpenHIM development](http://openhim.org/docs/dev-guide/openhim-development/)
25. [Create Audit](http://openhim.org/docs/api/audits/create/)
26. [GitHub - jembi/openhim-console: A webapp that provides a management console for the OpenHIM · GitHub](https://github.com/jembi/openhim-console)
27. [openhim mediator utils](https://github.com/jembi/openhim-mediator-utils)
28. [openhim-mediator-utils - npm](https://www.npmjs.com/package/openhim-mediator-utils)
29. [GitHub - jembi/openhim-mediator-engine-java: An engine for building OpenHIM mediators](https://github.com/jembi/openhim-mediator-engine-java)
30. [GitHub - jembi/openhim-mediator-mapping: An OpenHIM mediator for mapping incoming content to a different format · GitHub](https://github.com/jembi/openhim-mediator-mapping)
31. [OpenHIM: Revolutionizing Global Health Through Improved Health Information Exchange](https://www.jembi.org/post/openhim-revolutionizing-global-health-through-improved-health-information-exchange)
32. [OpenHIM Platform - GitBook](https://jembi.gitbook.io/openhim-platform)
33. [Getting Started](https://jembi.gitbook.io/openhim-platform/readme-1)
34. [Architecture](https://jembi.gitbook.io/openhim-platform/architecture)
35. [GitHub - openhie/instant-v2: Instantly deploy complex HIE components](https://github.com/openhie/instant-v2)
36. [CLI reference](https://jembi.gitbook.io/instant-v2/getting-started/cli)
37. [What are packages?](https://jembi.gitbook.io/instant-v2/package/what-are-packages)
38. [OpenHIM Documentation Release 1.3.0 Jembi Health Systems Aug 24, 2018](https://openhim.org/resources/openhim-v4.0.5.pdf)
39. [OpenHIM Documentation Release 1.3.0 Jembi Health Systems Oct 26, 2017](http://openhim.org/resources/openhim-v3.4.2.pdf)
40. [GitHub - jembi/openhim-legacy: OpenHIM is a open source Health Information Mediator built to facilitate interoperability between disparate Health Information Systems. · GitHub](https://github.com/jembi/openhim-legacy)
41. [GitHub - jembi/openhim-webui: This project is a web user interface for the OpenHIM project (https://github.com/jembi/openhim). It provides views and management of the transaction log, as well as monitoring statistics. · GitHub](https://github.com/jembi/openhim-webui)
42. [GitHub - jembi/openhim-docker](https://github.com/jembi/openhim-docker)
43. [Building a Basic Mediator](https://openhim.org/docs/tutorial/mediators/basic-scaffold/)
44. [openhim-mediator-tutorial/1\_Scaffold\_OpenHIM\_Mediator.md at master · jembi/openhim-mediator-tutorial · GitHub](https://github.com/jembi/openhim-mediator-tutorial/blob/master/1_Scaffold_OpenHIM_Mediator.md)
45. [Building a basic Orchestrator Mediator](https://openhim.org/docs/tutorial/mediators/orchestrator/)
46. [Integration of openIMIS FHIR\_R4 to openHIM - openIMIS - openIMIS Wiki](https://openimis.atlassian.net/wiki/spaces/OP/pages/2170486900/Integration+of+openIMIS+FHIR_R4+to+openHIM)
47. [openhie · GitHub Topics · GitHub](https://github.com/topics/openhie)
48. [Setup](https://jembi.github.io/openhim-mediator-mapping/docs/gettingStarted/setup/)
49. [openhim-console/README.md at master · jembi/openhim-console · GitHub](https://github.com/jembi/openhim-console/blob/master/README.md)
50. [GitHub - jembi/trace-odk-to-dhis2: Infrastructure scripts that will setup local instances of ODK and DHIS2 as part of a module training guide for TRACE · GitHub](https://github.com/jembi/trace-odk-to-dhis2)
51. [fix(mediator): authentification Basic auprès du Core OpenHIM by Blue-B-code · Pull Request #1 · Y-Note-SAS/openimis\_django\_openhim\_mediators · GitHub](https://github.com/Y-Note-SAS/openimis_django_openhim_mediators/pull/1)
52. [OpenHIM Mapping Mediator Setup Tutorial - YouTube](https://www.youtube.com/watch?v=I6NTXZvJxW0)
53. [Dockerized OpenHIM Mediators - openhie-interoperability-layer - OpenHIE Discourse](https://discourse.ohie.org/t/dockerized-openhim-mediators/2224)
54. [OpenHIM Mapping Mediator Setup Tutorial](https://discourse.ohie.org/t/openhim-mapping-mediator-setup-tutorial/3554)
55. [OpenHIM Mediator Bootstrap Scaffold Tutorial Using Docker - YouTube](https://www.youtube.com/watch?v=s-l60WMiZw8)
56. [Introducing OpenHIM Platform](https://m.youtube.com/watch?v=37MvrolxHto)
57. [Exploring shareable patient summaries - powered by OpenHIM Platform - YouTube](https://www.youtube.com/watch?v=oMeAmTUvaK4)
58. [AeHIN HOUR ARCHIVE](https://www.asiaehealthinformationnetwork.org/aehin-hour-archive/)
59. [Instant OpenHIE](https://academy.ohie.org/?sfwd-courses=instant-openhie)
60. [Digital Square on FHIR®](https://academy.ohie.org/?sfwd-courses=digital-square-on-fhir-fhir-101-refresher)
61. [Webinar: Introduction to OpenHIE and Interoperability for National Information Systems](http://bidinitiative.org/resource-library/posts/webinar-introduction-to-openhie-and-interoperability-for-national-information-systems/)
62. [Creating a Health Information Exchange System in Rwanda - OpenHIE](https://ohie.org/impact-stories/creating-a-health-information-exchange-system-in-rwanda/)
63. [(PDF) An Architecture and Reference Implementation of an Open Health Information Mediator: Enabling Interoperability in the Rwandan Health Information Exchange](https://www.academia.edu/22480639/An_Architecture_and_Reference_Implementation_of_an_Open_Health_Information_Mediator_Enabling_Interoperability_in_the_Rwandan_Health_Information_Exchange)
64. [Connecting the dots: Rwanda's digital Healthcare Revolution](https://ohie.org/wp-content/uploads/2024/08/RawandaHealthExchangeArchitecture.pdf)
65. [The Open Health Information Mediator: an Architecture for Enabling](https://www.cair.org.za/sites/default/files/2019-08/thesis-ryan-11-03-2015-FINALv3_2.pdf)
66. [GitHub - SoftmedTanzania/nhcr-mediator: An Openhim mediator for handling exchange of information between EMR systems and the Tanzania National Health Client Registry · GitHub](https://github.com/SoftmedTanzania/nhcr-mediator)
67. [TANZANIA Health Data Ecosystem Mapping](https://www.bmz-digital.global/wp-content/uploads/2024/10/TANZANIA-Health-Data-Ecosystem-Mapping-DIPC.pdf)
68. [SoftmedTanzania repositories · GitHub](https://github.com/orgs/SoftmedTanzania/repositories)
69. [GitHub - B-TECHBW/hie-botswana: Implementation of a National OpenHIE-based Health Information Exchange for Botswana · GitHub](https://github.com/B-TECHBW/hie-botswana)
70. [Field Notes - Projects we are hearing about - Communities & Projects - OpenHIE Wiki](https://wiki.ohie.org/display/CP/Field+Notes+-+Projects+we+are+hearing+about)
71. [SISNU - Système d'Information Sanitaire National Unique](https://portail.sisnu.net/)
72. [Configuration - OpenCR Documentation](https://intrahealth.github.io/client-registry/admin/configuration/)
73. [Security - OpenCR Documentation](https://intrahealth.github.io/client-registry/admin/security/)
74. [GSoC 2024: Integrating OpenELIS with a FHIR-Based Open Client Registry — Final Presentation](https://medium.com/@hermanmuhereza22/gsoc-2024-integrating-openelis-with-a-fhir-based-open-client-registry-final-presentation-7413d9b995a3)
75. [Integration with a Master Patient Index - Archives - OpenMRS Wiki](https://openmrs.atlassian.net/wiki/spaces/Archives/pages/25463494/Integration+with+a+Master+Patient+Index)
76. [GitHub - mherman22/openmrs-clinical-data-repository: The attempt here is to create a central data repository that ensures FHIR-based synhronization of patient data between two instances of OpenMRS.](https://github.com/mherman22/openmrs-clinical-data-repository)
77. [GitHub - DIGI-UW/sedish-fhir-pipeline: Map consolidated OpenMRS DB -\> FHIR (OpenCR + SHR) with SQLMesh · GitHub](https://github.com/DIGI-UW/sedish-fhir-pipeline)
78. [GitHub - jembi/covid19-immunization-tracking-package](https://github.com/jembi/covid19-immunization-tracking-package)
79. [GitHub - ahoazure/openhim-openimis-payment-orchestration-mediators](https://github.com/ahoazure/openhim-openimis-payment-orchestration-mediators)
80. [Instant OpenHIE: Simplifying Health Information Exchange Deployment](https://www.jembi.org/post/instant-openhie-simplifying-health-information-exchange-deployment)
81. [jembi/platform](https://deepwiki.com/jembi/platform)
82. [Field Notes - Projects we are hearing about - Communities & Projects - OpenHIE Wiki](https://wiki.ohie.org/pages/viewpage.action?pageId=129237313)
83. [OpenHIE Academy](https://academy.ohie.org/)
84. [Latest Education topics - OpenHIE Discourse](https://discourse.ohie.org/c/education/16)
85. [2019 OpenHIE Hackonnect-a-thon - Documents & Resources - OpenHIE Wiki](https://wiki.ohie.org/spaces/DR/pages/41943203/2019+OpenHIE+Hackonnect-a-thon)
86. [OpenHIE Academy Foundations](https://academy.ohie.org/?sfwd-courses=openhie-academy-foundations-certification-exam)
87. [Accueil](https://www.interopsante.org/)
88. [OpenHIM Documentation Release 1.3.0 Jembi Health Systems November 01, 2016](https://openhim.org/resources/openhim-v3.2.1.pdf)
89. [OpenHIM channel access should be audited through clients and roles - DEV Community](https://dev.to/jeffreyciend/openhim-channel-access-should-be-audited-through-clients-and-roles-4pf7)
90. [Install on CentOS](https://openhim.org/docs/next/how-to/install-on-centos/)
91. [National Strategy - Rwanda - 2018-2023 - Rwanda eHealth strategic plan 2018\_5\_v11](https://extranet.who.int/countryplanningcycles/sites/default/files/public_file_rep/RWA_Rwanda_Digital-Health-Strategy_2018-2023.Pdf)
92. [Interopérabilité SIH, guide pratique pour les DSI hospitaliers - gplexpert](https://gplexpert.com/interoperabilite-sih/)
