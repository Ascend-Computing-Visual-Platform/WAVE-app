# WAVE App

[English](../../../README.md) · [简体中文](../zh-CN/README.md) · [繁體中文](../zh-TW/README.md) · [日本語](../ja/README.md) · **Français** · [Español](../es/README.md)

Client HarmonyOS Phone natif autonome pour WAVE. Conçu avec ArkTS, ArkUI, Stage/UIAbility, Navigation, Camera Kit, Asset Store Kit, Network Kit, Image Kit, OHPM et Hvigor Wrapper, sans aucune implémentation Android. Les services backend sont fournis par le dépôt distinct [WAVE-cloud](https://github.com/Ascend-Computing-Visual-Platform/WAVE-cloud).

## Fonctionnalités implémentées

| Fonctionnalité | Périmètre d'implémentation |
|---|---|
| Connexion et restauration de session | Appels réels à `/api/v1/auth/login` et `/auth/me` ; le jeton d'accès (access token) est stocké uniquement dans Asset Store et les mots de passe ne sont jamais écrits sur disque |
| Console à 4 onglets | Accueil, Projets, Tâches, Moi ; prise en charge du changement d'espace de travail, du fil d'activité, des résumés hors ligne et de la resynchronisation |
| Projets et tâches | Lecture réelle des projets de niveau racine, jeux de données, versions, modèles et Jobs ; les détails incluent les métriques/loss/journaux/résultats/artefacts/checkpoints |
| Collecte d'images pour jeux de données | Sélection d'images locales, compression JPEG avec côté maximal ≤ 1920, téléversement vers les jeux de données accessibles en écriture par l'utilisateur après double confirmation, et consultation des images récentes via le contrat `preview_url` actuel |
| Assistant d'entraînement en 6 étapes | Utilise les modèles/combinaisons et listes blanches de checkpoints réels côté serveur ; exécute validate/quote/preview et crée de manière idempotente un Job `queued` après confirmation |
| Contrôle des Jobs | `pause`/`resume`/`retry`/`cancel` sont des transitions du plan de contrôle à schéma fixe ; l'arrêt cloud exige une double confirmation et repose sur les rappels ultérieurs du fournisseur (Provider) |
| Grand livre simulé (Mock) | Centimes entiers, clé d'idempotence, identifiant de grand livre unique, désactivé par défaut ; ne constitue ni un paiement réel ni une recharge fournisseur |
| Inférence cloud par caméra | L'utilisateur sélectionne le projet / modèle ONNX du projet ; prévisualisation arrière ; JPEG côté maximal ≤ 640 ; 5/2/1/0,5 FPS avec contre-pression à requête unique en cours et régulation de débit en cas de congestion ; ONNX Runtime réel cloisonné par propriétaire (owner-scoped) ; superposition des boîtes englobantes |
| Couche réseau sécurisée | Gestion centralisée Bearer/enveloppe/statut/erreur/délai d'expiration/annulation ; effacement de la session sur erreur 401 ; imposition de HTTPS sur les builds non-DEBUG |
| Confidentialité et suppression de compte | Affiche la Politique de confidentialité / les Conditions d'utilisation locales au premier lancement ; ne lit aucun jeton, n'effectue aucun appel réseau et ne demande aucun accès à la caméra avant le consentement ; prend en charge le retrait du consentement (effacement des identifiants/résumés locaux) et la soumission de demandes auditables de suppression de compte et de données |

Le bouton « Démarrer le test » est actuellement désactivé car le backend WAVE ne fournit pas encore de contrat auditable de création/exécution de tâche de test (`test-job`). Un Job d'entraînement à l'état `queued` indique uniquement qu'il est mis en file d'attente ; l'exécution réelle dépend toujours de la couche Training Agent / Provider.

## Interface et build de démonstration

L'interface s'appuie sur un système de design unifié dans `entry/src/main/ets/theme/WaveTheme.ets` (palette principale issue du dégradé violet du logo WAVE). Pour enregistrer des vidéos de démonstration des fonctionnalités, compilez avec `-p buildMode=demo` : les requêtes réseau reçoivent des réponses d'un cloud de démonstration embarqué avec une interface identique aux builds de production ; ce mode est désactivé dans les builds `release` et `debug`. Consultez [Build de démonstration et script d'enregistrement](docs/demo-recording.md) pour plus de détails.

## Compilation rapide

Prérequis : DevEco Studio 6.1 et HarmonyOS API 24 SDK. Si DevEco Studio n'est pas installé dans `E:\DevEco Studio`, définissez d'abord `DEVECO_STUDIO_HOME`.

```powershell
cd D:\GitHub\WAVE\repos\WAVE-app
& 'E:\DevEco Studio\tools\ohpm\bin\ohpm.bat' install --all
.\hvigorw.bat test --mode module -p module=entry@default -p product=default --no-daemon
.\hvigorw.bat assembleHap --mode module -p product=default `
  -p module=entry@default -p buildMode=debug --no-daemon
```

Compiler, installer et lancer sur l'émulateur Pura 90 (équivalent à cliquer sur Run dans DevEco) :

```powershell
.\scripts\run-on-emulator.ps1
```

HAP debug non signé : `entry\build\default\outputs\default\entry-default-unsigned.hap` (une fois la signature configurée, `entry-default-signed.hap` est généré dans le même répertoire).

Lors des tests de débogage sur téléphone, l'adresse API sur l'écran de connexion doit être une adresse WAVE-cloud joignable depuis le téléphone et inclure `/api/v1`. Les adresses de bouclage (loopback) ne fonctionnent que lorsque le backend et le client s'exécutent sur le même appareil. Les builds release masquent les adresses API personnalisées, les écritures simulées et les diagnostics internes, et se connectent par défaut à `https://wave-acvp-cloud.site/api/v1` ; définissez `WAVE_RELEASE_API_BASE_URL` pour surcharger cette valeur. `entry/hvigorfile.ts` valide et injecte l'adresse au moment de la compilation aussi bien dans l'IDE qu'en ligne de commande — n'écrivez pas directement de marqueurs `@param:` dans `buildProfileFields`.

## Préparation à la publication sur AppGallery

Ce dépôt ne stocke jamais de certificats release, de profils, de mots de passe, de comptes de validation ni d'identifiants AGC. Les vérifications côté code peuvent être exécutées directement :

```powershell
./scripts/release/check-repository-static.ps1
./scripts/release/run-code-linter.ps1
```

Après avoir configuré le backend HTTPS de production validé par l'éditeur et le Signing Config local dans DevEco, exécutez `scripts/release/build-release.ps1 -AssembleApp` pour compiler et vérifier l'APP signé. Ne considérez pas le paquet comme prêt pour la soumission tant que la signature, les tests sur appareil physique, le backend HTTPS public, les démarches juridiques/de qualification et les étapes manuelles AGC ne sont pas tous achevés.

## Documentation

- [Audit des API](docs/mobile-api-audit.md)
- [Architecture](docs/mobile-architecture.md)
- [Guide de développement](docs/mobile-development.md)
- [Build de démonstration et script d'enregistrement](docs/demo-recording.md)
- [Preuves de tests](docs/mobile-testing.md)
- [Limitations connues](docs/mobile-known-limitations.md)
- [Guide de publication AppGallery](../../release/appgallery-release-guide.md)
- [Ordre strict des actions manuelles](../../release/manual-actions.md)
- [Facteurs bloquants de publication](../../release/release-blockers.md)
- [Projet de Politique de confidentialité (zh-CN)](../../legal/privacy-policy-zh-CN.md)
- [Projet de Conditions d'utilisation (zh-CN)](../../legal/user-agreement-zh-CN.md)
- [Projet de Guide de suppression des données (zh-CN)](../../legal/data-deletion-guide-zh-CN.md)

## Notes de migration

L'application principale a été migrée dans ce dépôt depuis `mobile/harmony` dans le monorepo WAVE-cloud ; l'historique des commits du prototype original WAVE Camera et l'aperçu web `prototype/web-preview` sont conservés. Le flux de consultation et de téléversement d'images de jeux de données a été réimplémenté selon la session Asset Store, la couche réseau centralisée et les exigences HTTPS du client de production.

Le HAP actuel n'est pas signé et ne dispose d'aucune preuve d'acceptation complète sur téléphone physique ou émulateur. Une compilation réussie ne prouve pas le bon comportement de Camera Surface, des permissions d'exécution, de l'installation signée, du réseau mobile réel ni de l'entraînement cloud réel.
