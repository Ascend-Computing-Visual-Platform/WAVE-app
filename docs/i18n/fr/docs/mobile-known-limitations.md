# Limitations connues et limites de véracité du HarmonyOS Phone MVP

[English](../../../mobile-known-limitations.md) · [简体中文](../../zh-CN/docs/mobile-known-limitations.md) · [繁體中文](../../zh-TW/docs/mobile-known-limitations.md) · [日本語](../../ja/docs/mobile-known-limitations.md) · **Français** · [Español](../../es/docs/mobile-known-limitations.md)

> Date de situation : 2026-08-03. Ce document distingue les capacités vérifiées, implémentées (en attente d'acceptation sur appareil), simulées (Mock), limitées au contrat et bloquées par la couche d'exécution.

## État de livraison

| Capacité | Statut | Limite exacte |
|---|---|---|
| Projet Phone ArkTS/ArkUI | Compilé et vérifié | Compilation stricte API 24 et empaquetage du HAP debug non signé réussis |
| Connexion, restauration de session, console à 4 onglets | Implémenté, en attente d'acceptation sur appareil | Appelle les vraies API WAVE ; aucune preuve de compte/signature/installation sur appareil dans cette passe |
| Projets, jeux de données, modèles, versions, activité, détails des Jobs | Implémenté, en attente d'acceptation sur appareil | Lit les ressources détenues côté serveur ; la liste des projets reste limitée au niveau racine |
| Collecte d'image unique pour jeu de données | Implémenté, en attente d'acceptation sur appareil | Sélection `PhotoViewPicker`, conversion JPEG bornée, écritures propriétaire/collaborateur et consultation des images récentes ; ne prouve pas la capture Camera Kit |
| Assistant d'entraînement en 6 étapes | Implémenté (plan de contrôle) | Appels réels validate/quote/preview et création idempotente de Jobs `queued` ; ne signifie pas que l'entraînement a été exécuté |
| Entraînement réel | Bloqué par la couche d'exécution WAVE | Les Jobs `queued` nécessitent encore un Training Agent authentifié / une soumission et une remontée d'état réelles d'un fournisseur (Provider) |
| Création de tâche de test | Non implémenté, bloqué par la couche d'exécution WAVE | Le backend ne dispose pas d'un contrat auditable de création/exécution de tâche de test (`test-job`) ; bouton désactivé avec explication |
| Solde simulé et recharge simulée | Mock | Écrit uniquement dans le grand livre de test de la plateforme ; ne représente pas de paiements réels, d'actifs retirables ni de portefeuilles fournisseurs |
| Capture d'images Camera Kit et inférence ONNX réelle | Implémenté, en attente d'acceptation sur appareil | Le serveur exécute un véritable ONNX Runtime CPU cloisonné par propriétaire ; aucune garantie sur un matériel téléphonique spécifique ou sur la précision d'un modèle |
| Rendu des boîtes englobantes | Implémenté et testé unitairement | Les fonctions pures pour cover/contain, recadrage/échelle, miroir et rotation réussissent à 6/6 ; la géométrie de la Surface physique n'est pas encore vérifiée |
| Classification / segmentation / suivi | Contrats structurés uniquement | Types stricts réservés pour Top-K, masques polygone/RLE et identifiant/temps de suivi ; le rendu visuel complet n'est pas implémenté |
| Portail de confidentialité au premier lancement et retrait | Implémenté, compilé et testé unitairement, en attente d'acceptation sur appareil | Aucune restauration de session, requête réseau ou demande caméra avant le consentement ; le retrait stoppe les requêtes et efface les jetons, résumés et l'enregistrement du consentement |
| Demande de suppression de compte et de données | Implémenté (API + interface client) | Génère un identifiant de demande consultable pour revue manuelle ; ne signifie pas que le stockage objet, les sauvegardes ou les archives conservées par obligation légale sont supprimés |

## Compilation et appareils

- L'artefact de compilation est `entry-default-unsigned.hap` ; le dépôt ne contient ni `signingConfig`, ni clés privées de certificat, ni mots de passe.
- Aucun HarmonyOS Phone physique ni émulateur, aucun élément de signature valide et aucun compte réel n'étaient disponibles sur l'environnement de bureau lors de cette passe : il n'existe donc aucune preuve d'installation de HAP signé, de lancement, de boîtes de dialogue de permission ou de comportement sans plantage en arrière-plan/premier plan.
- La Camera Preview Surface, la concurrence d'accès caméra/les interruptions système, les changements d'orientation et les différentes tailles d'écran Phone doivent encore être vérifiés sur appareil physique.
- Le wrapper se replie localement sur `E:\DevEco Studio` ; les autres postes doivent définir `DEVECO_STUDIO_HOME`.

## Sessions, réseau et mode hors ligne

- Le backend n'émet que des jetons d'accès (access tokens), sans jeton de rafraîchissement, sans API de rafraîchissement et sans point de terminaison de révocation côté serveur. Une vraie erreur 401 efface les identifiants Asset Store et renvoie vers la connexion.
- Les builds debug permettent de basculer entre des points de terminaison HTTP/HTTPS joignables par le téléphone ; les builds release verrouillent l'URL publique HTTPS `/api/v1` injectée à la compilation et masquent le sélecteur d'adresse. Le domaine de production, les certificats release et la passerelle publique restent des prérequis externes.
- La Politique de confidentialité, les Conditions d'utilisation et le Guide de suppression ont été rédigés pour l'éditeur individuel `mratgnothing`, une équipe non constituée en société de 8 personnes, un numéro de téléphone public et une adresse de contact/d'enregistrement à Nankin, mais il manque encore une liste de sous-traitants de production, une adresse e-mail publique et des URL publiques actives — ces documents ne sont pas prêts pour une soumission finale en boutique.
- Preferences ne met en cache que les résumés utilisateur, espace de travail, projet et Job ; il ne met jamais en cache de jetons, mots de passe, images brutes, journaux complets, hyperparamètres ou historiques de métriques.
- Le mode hors ligne permet de lire les résumés en cache, désactive toutes les opérations d'écriture, affiche l'horodatage du cache et propose une relance manuelle. Il ne s'agit ni d'un entraînement hors ligne ni d'une inférence sur l'appareil.
- Aucun client ArkTS Socket.IO vérifié sur API 24 n'a été trouvé ; les Jobs utilisent un sondage REST au premier plan toutes les 5 secondes et arrêtent le sondage en arrière-plan.

## Projets, Jobs et exécution

- L'API des projets d'espace de travail ne retourne que les projets de niveau racine ; les projets imbriqués dans des dossiers ne sont pas agrégés récursivement dans le MVP.
- Le client mobile prend en charge le téléversement d'images uniques vers des jeux de données accessibles en écriture par l'utilisateur ; le téléversement par lots de données/modèles, l'annotation, Workflow Canvas et l'édition d'architectures de modèles ne sont pas fournis.
- `pause`/`resume`/`retry`/`cancel` sont des transitions d'état du plan de contrôle à schéma fixe marquées `control_plane_only=true` ; elles ne prouvent pas qu'un processus d'entraînement sous-jacent a été mis en pause ou repris.
- L'arrêt cloud est transmis via l'adaptateur du fournisseur avec une double confirmation dans l'interface ; l'arrêt effectif doit être confirmé par les mises à jour ultérieures de statut du fournisseur/Job.
- Les journaux de Job ne renvoient qu'une fin récente bornée, et l'historique des métriques comme les journaux sont plafonnés aux 100 dernières entrées côté serveur ; le téléphone ne met pas en cache les historiques complets.

## Facturation et fournisseurs

- `COMPUTE_MOCK_GRANT_ENABLED` vaut `false` par défaut. Même lorsqu'il est activé, les montants sont limités à des centimes entiers bornés audités par des clés d'idempotence cloisonnées par propriétaire et des identifiants `BillingLedger` uniques.
- Les `mock_price` de SKU, stocks, devis, états de disponibilité des fournisseurs, aperçus, vérifications préalables et simulations ne garantissent jamais une disponibilité réelle, des tarifs réels ni la création de ressources cloud.
- L'existence de vrais pipelines backend pour AutoDL/ModelArts ne signifie pas qu'une tâche réelle a automatiquement réussi du simple fait de la présence de l'interface mobile. PAI ne dispose toujours d'aucune preuve d'acceptation sur compte réel.
- Les builds release masquent les commandes d'écriture de recharge simulée et les diagnostics internes Provider/Training Agent ; le code mock/simulation reste uniquement destiné au débogage et aux tests serveur contrôlés et ne constitue pas une capacité de paiement.

## Inférence

- Le client capture des images à une cadence configurable de 5/2/1/0,5 FPS (2 FPS par défaut), en les recompressant via Image Kit en JPEG de côté maximal ≤ 640 et qualité 72 ; aucun téléversement concurrent n'a lieu tant qu'une requête est en cours.
- En cas de congestion RTT, l'intervalle s'adapte en ralentissant jusqu'à 2 secondes ; il ne s'agit ni de streaming vidéo ni d'inférence locale hors ligne.
- Le serveur accepte les fichiers JPEG/PNG/WebP non vides jusqu'à 20 Mo ; les erreurs de décodage ou des entrées/sorties ONNX incompatibles renvoient de vraies erreurs, et le client ne synthétise jamais de prédictions fixes.
- L'identifiant de requête, la version du modèle, la latence ONNX et la latence totale serveur sont des mesures réelles. Les décompositions de prétraitement et de post-traitement qui ne sont pas mesurées indépendamment ne sont jamais fabriquées.
