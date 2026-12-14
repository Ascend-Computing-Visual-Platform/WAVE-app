# Compte-rendu des tests de préparation à la publication HarmonyOS AppGallery

[English](../../../mobile-testing.md) · [简体中文](../../zh-CN/docs/mobile-testing.md) · [繁體中文](../../zh-TW/docs/mobile-testing.md) · [日本語](../../ja/docs/mobile-testing.md) · **Français** · [Español](../../es/docs/mobile-testing.md)

Pour la dernière reproduction des échecs de validation 2.0.0 et la vérification release, consultez [Compte-rendu des correctifs du 2026-11-19](../../../release/appgallery-fixes-2026-11-19.md). Le contenu du 2026-08-03 ci-dessous constitue un historique et ne peut pas servir de preuve de conformité pour la version actuelle ni pour un paquet signé de production.

## Vérification de suivi éditeur individuel (2026-08-03)

- Branche isolée : `codex/appgallery-personal-release`
- Base post-fusion : `origin/master@9f864c3`
- Bundle Name : `com.wavecloud.mobile`
- Version : `1.0.0 (1000000)`
- Nouveau HAP debug non signé : 829 179 octets
- SHA-256 : `03E1749781E9CE007DCE1E1D29544F461164835A1DE6AF050AC389ADFEEDA383`
- Appareil : émulateur Phone HarmonyOS 6.1.0.126(SP1DEVC00E120R4P11), x86_64

Le build final a été installé par-dessus les données existantes via `hdc install -r` sans effacer les données de l'application. Le démarrage à froid s'est arrêté sur l'écran de consentement de confidentialité `2026-08-03-v3`, et la session de connexion précédente n'a pas été restaurée avant le consentement ; la Politique de confidentialité et les Conditions d'utilisation se sont toutes deux ouvertes proprement depuis l'écran, affichant le responsable du traitement des données personnelles `mratgnothing`, le numéro de téléphone de contact ainsi que l'adresse de contact/d'enregistrement à Nankin sans aucun champ factice non rempli. La permission `CAMERA` est restée à `-1`, prouvant que l'écran de premier lancement n'a déclenché aucune demande d'autorisation caméra.

Ce n'est qu'après avoir appuyé sur « Accepter et continuer » que l'application a restauré la session de connexion existante et ouvert la console mobile ; après un nouvel arrêt forcé suivi d'un démarrage à froid, l'état de consentement v3 et la session existante ont tous deux été restaurés normalement. L'onglet Projets a chargé l'espace de travail courant et 1 projet de niveau racine sans aucune erreur. L'accès à l'écran Caméra a d'abord affiché la notice d'utilisation du téléversement avec `CAMERA` toujours à `-1` ; la boîte de dialogue du système n'est apparue qu'après un appui sur « Comprendre et demander la permission caméra ». La sélection de « Refuser » a affiché « Permission caméra refusée ; les autres fonctionnalités de la console restent disponibles » ainsi qu'un bouton de nouvelle tentative après modification des paramètres système ; la permission est restée à `-1` et l'application n'a pas planté.

Les journaux de processus n'ont enregistré que deux entrées de cycle de vie propres à l'application (`EntryAbility created` et `WAVE page loaded`), sans fuite de jeton, mot de passe, image ni charge utile API complète. Les passages en arrière-plan/premier plan via Home/réouverture se sont déroulés sans plantage ; les entrées concurrentes QoS `errno=4` dans les journaux système provenaient de composants système de l'émulateur et non de défaillances de l'application.

CodeLinter a retourné `defects=[]` sur l'ensemble des 26 fichiers ArkTS ainsi que sur le résumé du projet ; les vérifications de types Hypium/ArkTS et la compilation du HAP debug ont toutes réussi. Les garde-fous release stricts ont bloqué comme prévu, les seules entrées externes au code étant la véritable `WAVE_RELEASE_API_BASE_URL` et les éléments de signature privés de l'utilisateur.

Les trois documents HTML juridiques ont été rendus dans un vrai Chromium avec un viewport 390×844. L'inspection initiale a détecté un débordement horizontal dû au modèle de boîte par défaut ; après le passage à `border-box`, les trois pages ont mesuré `clientWidth=390`, `scrollWidth=390` et `bodyWidth=390`, sans aucun débordement horizontal.

La capture avec caméra autorisée, l'inférence d'image réelle et une matrice de téléphones physiques n'ont pas été exécutées lors de cette passe, et les résultats d'un build debug non signé sur émulateur ne sont pas présentés comme des preuves de mise en boutique. L'acceptation restante exige toujours un backend HTTPS de production joignable, un compte de validation, des éléments de signature privés valides, des URL publiques de confidentialité/conditions et un téléphone physique.

---

> Date de vérification : 2026-08-03
>
> Branche : `release/appgallery-readiness`
>
> Base WAVE-app : `origin/master`@`da822f9` ; base WAVE-cloud : `origin/dev`@`c1db36a`

## Commandes automatisées

```powershell
# HarmonyOS pure-function unit tests
cd D:\GitHub\WAVE-app
./scripts/release/check-repository-static.ps1
./scripts/release/run-code-linter.ps1
.\hvigorw.bat test --mode module -p module=entry@default -p product=default --no-daemon

# unsigned debug HAP
.\hvigorw.bat assembleHap --mode module -p product=default `
  -p module=entry@default -p buildMode=debug --no-daemon

# Full backend regression
cd D:\GitHub\WAVE-cloud
.\.venv\Scripts\python.exe -m pytest backend/tests -q -p no:cacheprovider

# Syntax & patch checks
.\.venv\Scripts\python.exe -m compileall -q backend/app backend/tests
git diff --check
```

## Résultats vérifiés

| Périmètre | Résultat | Preuve / couverture |
|---|---|---|
| Compilation stricte ArkTS | Réussi | HarmonyOS 6.1.1 API 24 ; tous les chemins Camera/Network/Asset Store/Image Kit compilés |
| Compilation en mode release | `BLOCKED` | Aucune véritable `WAVE_RELEASE_API_BASE_URL` fournie ; le test négatif du wrapper a confirmé un échec immédiat plutôt qu'un faux succès avec un domaine d'exemple |
| Hypium | 12/12 réussis | OverlayMapper 6, DatasetCollectionService 3, version de politique de confidentialité 1, nettoyage de session en mémoire 1, masquage des erreurs sensibles 1 |
| Huawei CodeLinter | Réussi | Les 26 fichiers `entry/src/main/ets` et le résumé du projet ont retourné `defects=[]` |
| Contrôle statique de publication | `CODE_ONLY_PASS` | JSON/JSON5 38, Markdown 23 ; a explicitement averti que l'URL de production réelle et la signature n'étaient pas configurées |
| Couverture OverlayMapper | lignes 92,86 %, fonctions 100 %, branches 77,78 % | `entry/.test/default/outputs/test/reports/inference/index.html` ; artefacts de test exclus de Git |
| Suite complète pytest backend | 596 réussis, 2 ignorés | Code de sortie 0 ; 558 avertissements de dépréciation de dépendances préexistants ; 314,10 s |
| pytest demandes de suppression | 3/3 réussis | Auth, confirmation fixe, création/requête/réutilisation/révocation, suppression instantanée désactivée par défaut |
| Tests de migration Alembic | 1 réussi, 2 ignorés | Mise à niveau SQLite/présence de tables/rétrogradation réussies ; URL PostgreSQL/MySQL non configurées donc ignorées |
| HAP debug non signé | Compilation réussie | 829 179 octets ; seul avertissement Hvigor : absence de `signingConfig` |

HAP non signé final :

```text
entry\build\default\outputs\default\entry-default-unsigned.hap
SHA-256 03E1749781E9CE007DCE1E1D29544F461164835A1DE6AF050AC389ADFEEDA383
```

## Liste de contrôle d'acceptation manuelle / sur appareil physique

Les éléments suivants requièrent une signature valide, un HarmonyOS Phone physique, un backend de production joignable, un compte de validation et des modèles ONNX appartenant à l'utilisateur. L'environnement local ne remplissant pas ces conditions, aucun élément n'est marqué comme validé :

- Installation du HAP signé, lancement, mise en page compacte à 4 onglets, mode sombre, zones sûres et vérification d'absence de plantage en arrière-plan/premier plan ;
- Octroi initial, refus et refus permanent suivi de la réactivation de `CAMERA` dans les paramètres système sur un téléphone physique ;
- Caméra arrière occupée par une autre application, interruption système, recréation de Surface, changements d'orientation et navigation entre écrans ;
- Connexion téléphone vers WAVE-cloud en LAN/HTTPS, erreur 401, délais d'expiration, annulation, résumés hors ligne et relance manuelle ;
- Sélection/annulation `PhotoViewPicker`, limite de 20 Mo, conversion JPEG, téléversement vers un jeu de données accessible en écriture et URL d'aperçu signées ;
- Modèle ONNX réel appartenant à l'utilisateur renvoyant des prédictions propres au modèle sur des images JPEG caméra avec des boîtes englobantes géométriquement alignées sur la Preview Surface ;
- 5/2/1/0,5 FPS, JPEG côté maximal 640 px, contre-pression à requête unique en cours, régulation de congestion RTT, mémoire et comportement thermique sur différents téléphones ;
- Signature release, chaîne de certificats HTTPS et validation du paquet de publication.

## Interprétation des preuves

Le succès d'Hvigor prouve que le code ArkTS, les ressources, les permissions et la configuration actuels du projet s'empaquettent proprement avec la chaîne d'outils locale API 24. Hypium prouve que les transformations de coordonnées, la validation d'URL, les versions de politique, le nettoyage de session et la logique de masquage d'erreurs réussissent localement. CodeLinter confirme l'absence de défauts statiques. `pytest` prouve que les permissions serveur, validations, mécanismes d'idempotence, migrations et réponses compatibles passent la régression.

Ces preuves ne démontrent **pas** l'installation signée, le cycle de vie Camera Kit sur téléphone, le réseau mobile réel, l'entraînement cloud réel, la facturation fournisseur réelle ni la précision d'un modèle spécifique. Les Jobs en file d'attente, devis, aperçus, vérifications de disponibilité, simulations et écritures de grand livre simulé ne constituent pas des preuves de boucles d'exécution réelles.
