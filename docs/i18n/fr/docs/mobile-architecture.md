# Architecture du MVP mobile HarmonyOS

[English](../../../mobile-architecture.md) · [简体中文](../../zh-CN/docs/mobile-architecture.md) · [繁體中文](../../zh-TW/docs/mobile-architecture.md) · [日本語](../../ja/docs/mobile-architecture.md) · **Français** · [Español](../../es/docs/mobile-architecture.md)

> Plateforme cible : HarmonyOS Phone
> Chaîne d'outils : DevEco Studio 6.1, HarmonyOS 6.1.1 / API 24, OHPM 6.1.2.285, Hvigor 6.24.4
> Projet : dépôt autonome `Ascend-Computing-Visual-Platform/WAVE-app`

## Périmètre produit

La première version est une console mobile et un client d'inférence cloud par caméra pour WAVE-cloud, couvrant :

- Connexion réelle à un compte WAVE, restauration du jeton d'accès depuis Asset Store et retour à l'écran de connexion en cas de 401 ;
- Quatre onglets inférieurs : Accueil, Projets, Tâches et Moi ;
- Résumés des espaces de travail, projets de niveau racine, jeux de données, versions de projets, modèles, activités, Jobs et comptes simulés (Mock) ;
- Sélecteur d'images système, redimensionnement JPEG borné, téléversement vers des jeux de données accessibles en écriture par l'utilisateur et consultation des images récentes ;
- Filtrage et détails des Jobs : progression, métriques courantes/historiques, courbe de loss, journaux récents, horodatages, limites fournisseur/appareil/coût, informations d'échec, résultats, artefacts et checkpoints ;
- Assistant d'entraînement en 6 étapes adapté aux petits écrans : contraintes de modèles réelles côté serveur, validate, quote, preview et création idempotente de Jobs `queued` ;
- Recharges simulées (Mock) désactivées par défaut, en centimes entiers, idempotentes et auditables ;
- Prévisualisation arrière Camera Kit, capture d'images JPEG compressées, contre-pression à requête unique en cours (single-in-flight), régulation de débit en cas de congestion, inférence ONNX Runtime cloisonnée par propriétaire et superposition des boîtes englobantes ;
- Résumés hors ligne bornés, désactivation des actions d'écriture hors ligne, resynchronisation à la reconnexion, ressources pour le mode sombre et gestion des zones sûres (safe area).

Hors périmètre MVP : dossiers de projets récursifs, téléversement par lots de données/modèles, Workflow Canvas, annotation, paiements réels, flux vidéo, inférence locale hors ligne et visualisations complètes de classification/segmentation/suivi. La collecte d'image unique pour jeu de données est incluse dans le MVP. Le backend ne disposant pas d'un contrat auditable de création de tâche de test, « Démarrer le test » est explicitement désactivé.

## Architecture de l'information

```text
Navigation
├── Connexion : adresse du serveur de dev, nom d'utilisateur/mot de passe, restauration de session
└── Onglets authentifiés
    ├── Accueil : espace de travail, aperçu de l'état, raccourcis entraînement/caméra/collecte d'images, Jobs à surveiller, activité
    ├── Projets : liste → détail du projet → versions/jeux de données/modèles/Jobs/collecte d'images
    │                    ├── Assistant d'entraînement en 6 étapes
    │                    └── Inférence cloud par caméra
    ├── Tâches : filtres projet/statut → détail/contrôle/résultats/journaux du Job
    └── Moi : compte, espace de travail, grand livre Mock/SKU/devis/journal, réseau/confidentialité/build, déconnexion
```

`Navigation`/`NavPathStack` gère les destinations de détail et de flux de travail, tandis que `Tabs` ancre les quatre points d'entrée principaux.

## Couches

```mermaid
flowchart TD
  UI["ArkUI Index / InferencePanel / DatasetCollectorPanel"]
  Domain["Services Auth / Console / JobCreation / Inference / DatasetCollection"]
  HTTP["ApiClient typé : Bearer, enveloppe, délai d'expiration, annulation, politique HTTPS"]
  Cache["SummaryCache : résumés assainis dans Preferences"]
  Vault["TokenVault : Asset Store"]
  Camera["CameraFrameController + FrameCompressor"]
  Mapper["Transformation pure OverlayMapper"]
  API["WAVE-cloud /api/v1"]

  UI --> Domain --> HTTP --> API
  UI --> Cache
  UI --> Vault
  UI --> Camera --> Domain
  Domain --> Mapper --> UI
```

- `config/` : valeurs par défaut centralisées de l'API de développement ; les pages ne codent jamais en dur des URL de service spécifiques.
- `entryability/` : `UIAbility` du modèle Stage.
- `pages/` : Navigation racine, connexion, quatre onglets et destinations projet/Job/assistant d'entraînement.
- `components/` : tranches verticales pour l'inférence cloud par caméra et la collecte d'images de jeux de données.
- `models/` : interfaces ArkTS explicites ; zéro `any`/`unknown` dans le code source.
- `services/` : orchestration des API métier ; les pages n'instancient jamais `HttpRequest`.
- `security/` : cycle de vie du jeton d'accès dans Asset Store.
- `state/` : session en mémoire et cache de résumés assainis.
- `camera/` : permissions d'exécution, Preview/PhotoOutput arrière, recompression JPEG bornée et libération des ressources.
- `inference/` : fonctions pures pour la correspondance recadrage/échelle/rotation/miroir/contain/cover des boîtes englobantes de détection.

Ce projet ne contient aucune implémentation Android, Kotlin, Java ou Compose.

## Réseau, sessions et mode hors ligne

- La connexion utilise `form-urlencoded`, les appels métier injectent les jetons Bearer de manière centralisée, et les téléversements d'inférence/jeux de données utilisent Network Kit en JPEG multipart.
- `ApiClient` gère uniformément les codes de statut HTTP, les enveloppes `ok/error/detail`, les codes 401/403, 402, 404, 409, 422, les délais d'expiration de connexion/lecture et l'annulation.
- Chaque requête Network Kit définit des délais d'expiration de connexion et de lecture ; masquer ou détruire une page invoque `cancelAll`. Les builds non-DEBUG autorisent exclusivement HTTPS.
- Le serveur n'émet aucun jeton de rafraîchissement. Une vraie erreur 401 efface Asset Store et l'état de session en mémoire, puis renvoie vers la connexion ; le client ne simule jamais de rafraîchissement.
- Les mots de passe sont effacés après la connexion ; les jetons d'accès vivent uniquement dans Asset Store / en mémoire. Les messages d'erreur n'exposent jamais de jetons, mots de passe, identifiants fournisseur ou images brutes.
- Après une synchronisation réussie, `SummaryCache` stocke des résumés assainis des utilisateurs/espaces de travail/projets/Jobs. Lorsque le backend est injoignable, l'horodatage du cache s'affiche, les actions d'écriture sont désactivées et une relance manuelle rétablit la connectivité.
- Les Jobs se synchronisent immédiatement au premier plan et utilisent un sondage unique en cours (single-flight) toutes les 5 secondes ; le sondage s'arrête en arrière-plan. Un WebSocket standard n'est jamais présenté à tort comme Socket.IO.

## Limites d'entraînement et de facturation

L'assistant en 6 étapes utilise uniquement les combinaisons modèle de tâche / modèle / format de jeu de données retournées par le serveur pour sélectionner un projet réel, un jeu de données, une version de projet et un modèle pris en charge ; les checkpoints optionnels ne listent que les noms de fichiers issus de la liste blanche du backend. L'utilisateur configure ensuite `epochs`/`batch`/`imgsz`/`optimizer`/`lr`/`workers` et choisit un contrat GPU Agent local, Docker local ou ModelArts.

`/task-specs/validate`, `/compute/quote` et `/pipelines/preview` sont tous des appels réels en lecture seule vers le plan de contrôle. Après confirmation, `/pipelines/jobs` est appelé avec une clé `Idempotency-Key` stable cloisonnée par utilisateur — un rejeu renvoie le même Job et des paramètres contradictoires retournent 409. Le statut retourné est `queued` ; le téléphone ne crée jamais automatiquement de `ComputeSession` et ne prétend jamais que l'entraînement a démarré.

La recharge simulée (Mock) n'accepte que des centimes entiers bornés, vérifie l'utilisateur courant, prend en charge le rejeu idempotent et la détection de conflits, génère un identifiant de grand livre déterministe et est protégée par un interrupteur serveur désactivé par défaut. L'interface affiche toujours : « Solde de test de la plateforme uniquement ; ne représente pas de paiements réels ni de fonds retirables. »

## Inférence cloud par caméra

```text
L'utilisateur sélectionne le projet / modèle ONNX du projet
  → Notice d'utilisation et octroi de la permission CAMERA à l'exécution
  → Preview arrière + PhotoOutput JPEG
  → Redimensionnement Image Kit (côté maximal ≤ 640) / réencodage qualité 72
  → Planificateur 5/2/1/0,5 FPS, téléversement unique en cours, régulation de congestion RTT
  → JWT POST /api/v1/deploy/inference
  → ONNX Runtime CPU cloisonné par propriétaire
  → Réponse structurée request/model/task/image/prediction/latency
  → Correspondance de coordonnées bbox de détection et superposition ArkUI
```

Le client affiche le RTT client, la latence serveur totale, la latence ONNX, le FPS effectif, le nombre d'images téléversées/ignorées, la taille JPEG en octets et les dimensions. Les nouvelles images sont ignorées tant qu'une requête précédente est encore en cours. L'arrêt, le masquage de la page, la destruction de la Surface ou une interruption système de la caméra arrêtent la planification, annulent les requêtes réseau et libèrent les ressources session/output/input. Les images brutes ne sont jamais enregistrées sur disque.

`OverlayMapper` est une fonction pure sans dépendances UI/Camera, gérant le recadrage centré (center crop), cover/contain, les rotations 0/90/180/270, le miroir horizontal et le bornage (clamping). La caméra arrière utilise actuellement rotation 0 / miroir false ; l'orientation du capteur physique et le comportement de la Surface nécessitent encore une vérification en conditions réelles.

## Permissions et confidentialité

Seules `ohos.permission.INTERNET`, `ohos.permission.GET_NETWORK_INFO` et `ohos.permission.CAMERA` sont déclarées. L'écran caméra explique d'abord l'utilisation du téléversement et attend que l'utilisateur déclenche l'autorisation système ; en cas de refus, il propose une nouvelle tentative et un guide vers les paramètres système sans bloquer les autres écrans.

Le client mobile n'accède jamais directement aux bases de données, clés OBS AK/SK, jetons fournisseur, clés API de service en ligne ou clés privées de signature. Les actions d'arrêt distant à haut risque restent encadrées par l'autorisation côté serveur, des schémas fixes et une double confirmation côté client.
