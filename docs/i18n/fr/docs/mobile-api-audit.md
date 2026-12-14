# Audit des API mobiles HarmonyOS

[English](../../../mobile-api-audit.md) · [简体中文](../../zh-CN/docs/mobile-api-audit.md) · [繁體中文](../../zh-TW/docs/mobile-api-audit.md) · [日本語](../../ja/docs/mobile-api-audit.md) · **Français** · [Español](../../es/docs/mobile-api-audit.md)

> Date de l'audit : 2026-08-01
> Branche App : `codex/migrate-harmony-console` ; source du contrat backend : WAVE-cloud `codex/feat-harmony-mobile-mvp`
> Base d'analyse : routes FastAPI/OpenAPI, modèles Pydantic/SQLAlchemy, services et tests backend, ainsi que le client Web API. Le client HarmonyOS utilise exclusivement `/api/v1/*`.

## Résumé

WAVE-cloud prend déjà en charge le plan de contrôle en lecture du Phone MVP : connexion/utilisateur, espaces de travail, projets de niveau racine, versions, jeux de données, modèles, activité, résumés/détails/résultats/checkpoints des Jobs, validation TaskSpec, prévisualisation/mise en file d'attente de pipeline, catalogue de calcul/devis, grand livre simulé (Mock) et inférence mono-image ONNX Runtime cloisonnée par propriétaire (owner-scoped).

Cette branche a ajouté quatre catégories de contrats backend afin de fermer les boucles de sécurité mobile :

1. Actions Job `pause`/`resume`/`retry`/`cancel` à schéma fixe et consultation bornée de la fin des journaux réservée au propriétaire (owner-only) ;
2. Protection par `Idempotency-Key` cloisonnée par utilisateur contre le rejeu, les conflits et la concurrence sur `/pipelines/jobs` ;
3. Recharges simulées (Mock) désactivées par défaut, en centimes entiers, idempotentes et à `BillingLedger` unique, ainsi que les requêtes de grand livre du propriétaire ;
4. Validation MIME/fichier vide/taille pour le téléversement d'inférence, plus l'identifiant de requête, la version du modèle, le type de tâche et la latence totale réelle.

Principales lacunes restantes :

- L'authentification n'émet qu'un jeton d'accès (access token) — aucun jeton de rafraîchissement (refresh token), aucune API de rafraîchissement et aucune révocation côté serveur ;
- La création de pipeline ne fait que persister un `TrainingJob` à l'état `queued` ; l'entraînement réel requiert toujours les couches d'exécution aval Training Agent / ComputeSession / Provider ;
- Aucun contrat réutilisable de création/exécution de tâche de test (`test-job`) n'existe, donc le client mobile ne fabrique pas de tâches de test factices ;
- La liste des projets ne retourne par défaut que les projets de niveau racine, sans API d'agrégation légère retournant tous les projets lisibles en une fois ;
- Les tarifs/stocks de SKU, la disponibilité des fournisseurs (provider readiness), les aperçus de charge utile, les vérifications préalables (preflight) ou les simulations ne constituent pas une preuve que des ressources cloud réelles ont été créées ;
- Le serveur prend en charge Socket.IO, mais aucun client ArkTS Socket.IO vérifié sur la chaîne d'outils locale API 24 n'existe ; le MVP utilise un sondage REST au premier plan toutes les 5 secondes ;
- La suppression de compte fournit désormais des contrats réservés au propriétaire pour la demande, la consultation et la révocation ; les demandes entrent en revue manuelle et ne simulent jamais la suppression du stockage objet ou des sauvegardes.

## Limites d'exécution et de véracité

| Capacité | État actuel du code | Position de l'interface Phone |
|---|---|---|
| Training Agent local | Peut s'authentifier, réclamer et exécuter certains Jobs d'entraînement | Attend la couche d'exécution après `queued` ; l'état en base de données ne prouve pas la fin de l'entraînement |
| AutoDL | Dispose d'un pipeline historique validé en conditions réelles | Soumettable lorsque la configuration réelle est présente ; l'interface ne prétend pas d'elle-même qu'une exécution réelle a eu lieu |
| Huawei ModelArts | Dispose d'un vrai pipeline de création/statut/arrêt/artefacts | L'assistant sélectionne uniquement les contrats et met les Jobs en file ; le téléphone ne contourne jamais le serveur pour appeler le fournisseur directement |
| Aliyun PAI | Adaptateur uniquement ; aucune validation sur compte réel à ce jour | Ne jamais revendiquer une boucle fermée réelle |
| Compte plateforme simulé (Mock) | Plan de contrôle simulé | Affiche systématiquement : « Solde de test de la plateforme uniquement ; ne représente pas de paiements réels ni de fonds retirables. » |
| `/deploy/inference` | Inférence réelle mono-image ONNX Runtime CPU cloisonnée par propriétaire | Sortie de détection entièrement rendue ; classification/segmentation/suivi réservent uniquement des champs structurés |
| FunctionGraph / déploiement cloud partiel | Aperçu / contrat uniquement | Ne jamais afficher comme un service réel publié |

Les preuves dans le code se trouvent principalement dans `backend/app/tasks/training_agent_worker.py`, `backend/app/routers/jobs.py`, `backend/app/routers/compute.py`, `backend/app/services/compute_providers/`, `backend/app/routers/deploy.py` et les tests associés.

## API réellement utilisées par le Phone MVP

Tous les points de terminaison sauf la connexion exigent un Bearer JWT. Toutes les autorisations sont appliquées côté serveur par des contrôles owner/workspace/project/dataset ; le filtrage côté client ne constitue jamais une frontière d'autorisation.

| Scénario | Méthode et chemin | Réponse / contraintes |
|---|---|---|
| Connexion | `POST /auth/login` | `form-urlencoded` ; retourne access token + user ; aucun refresh token |
| Restauration utilisateur | `GET /auth/me` | Utilise le jeton existant ; retour à la connexion sur 401 |
| Soumettre une demande de suppression | `POST /auth/me/deletion-requests` | Utilisateur courant, double confirmation fixe ; retourne l'ID de demande et le statut `pending`/`processing` ; ne supprime pas immédiatement |
| Consulter la demande de suppression | `GET /auth/me/deletion-requests/latest` | Retourne uniquement la dernière demande de l'utilisateur courant ; le client affiche le statut |
| Espaces de travail | `GET /workspaces/` | Espaces de travail, rôles et compteurs de ressources de l'utilisateur courant |
| Projets de niveau racine | `GET /workspaces/{slug}/projects` | Permission de lecture par projet ; exclut les projets imbriqués dans des dossiers |
| Versions de projet | `GET /workspaces/{slug}/projects/{projectSlug}/versions` | Utilisé dans les détails du projet et le `version_id` du TaskSpec d'entraînement |
| Jeux de données | `GET /datasets` | Filtré selon les permissions du service de jeux de données ; utilisé pour le résumé de projet et les cibles de collecte d'images |
| Parcourir les images du jeu de données | `GET /datasets/{id}/browse?page_size=24` | Retourne le `preview_url` courant et la pagination ; le serveur vérifie la permission de lecture |
| Téléversement d'image unique | `POST /datasets/{id}/images` | JPEG multipart ; le serveur vérifie la permission d'écriture et crée une tâche d'annotation `pending` |
| Modèles du projet | `GET /models?project_id={id}` | Les détails d'entraînement affichent les modèles ; la caméra sélectionne uniquement les `.onnx` |
| Activité récente | `GET /activity/?limit=10` | Résumé d'activité Job/Copilot |
| Liste des Jobs / par projet | `GET /jobs`, `GET /jobs?project_id={id}` | Propriétaire uniquement (owner-only) ; le client filtre l'affichage par projet/statut |
| Disponibilité du Training Agent | `GET /jobs/agent/status` | Retourne uniquement configured/online/runner/last seen ; ne retourne jamais le secret de l'Agent |
| Détails du Job | `GET /jobs/{id}` | Inclut created/updated/start/finish, progression, métriques/historique, et champs disponibles provider/device/cost/failure |
| Journaux récents du Job | `GET /jobs/{id}/logs?limit=30` | Fin de journal bornée réservée au propriétaire ; l'Agent conserve les 100 dernières entrées |
| Résultat du Job | `GET /jobs/{id}/result` | Métriques finales, artefacts, modèles produits, état de disponibilité au déploiement |
| Checkpoints | `GET /jobs/{id}/checkpoints` | Métadonnées des checkpoints OBS ou locaux |
| Contrôle fixe du Job | `POST /jobs/{id}/control` | `action` restreint à `pause`/`resume`/`retry`/`cancel` ; les transitions invalides retournent 409 ; `control_plane_only=true` |
| Arrêt d'un Job cloud | `POST /jobs/{id}/stop` | Uniquement pour cloud + remote job id ; l'issue réelle dépend du rappel du fournisseur |
| Modèles de tâches | `GET /task-templates` | Source unique prise en charge des combinaisons tâche/modèle/format de jeu de données dans l'assistant |
| Validation TaskSpec | `POST /task-specs/validate` | Validation Pydantic stricte et avertissements ; n'exécute pas l'entraînement |
| Aperçu de pipeline | `POST /pipelines/preview` | Retourne uniquement le plan/les étapes du plan de contrôle ; ne crée aucune ressource |
| Job `queued` idempotent | `POST /pipelines/jobs` + `Idempotency-Key` | Crée un `TrainingJob` en file ; même clé + mêmes paramètres rejoue, même clé + paramètres différents retourne 409 |
| SKU | `GET /compute/skus` | Inclut `mock_price`, notes, `available_count` ; la source doit être affichée dans l'interface |
| Disponibilité des fournisseurs cloud | `GET /compute/providers/status` | Retourne le mode simulation/live et les noms de config présents/manquants par fournisseur ; ne retourne jamais les valeurs secrètes |
| Compte simulé (Mock) | `GET /compute/account` | `balance`/`frozen`/`available` en centimes, `mock=true` |
| Devis d'entraînement | `POST /compute/quote` | Estimation de référence en lecture seule et vérification du compte ; ne crée pas de `ComputeSession` |
| Recharge simulée (Mock) | `POST /compute/account/mock-grant` | Centimes entiers, bornés, propriétaire + clé d'idempotence, ID de grand livre, désactivé par défaut |
| Grand livre simulé (Mock) | `GET /compute/account/ledger?limit=30` | Propriétaire uniquement ; retourne l'ID de grand livre, solde avant/après, horodatage et indicateur mock |
| Inférence mono-image réelle | `POST /deploy/inference?model_id=...` | JPEG multipart ; contrôle propriétaire ; ONNX Runtime réel ; max 20 Mo |

## Ajustements de compatibilité backend

| Modification | Stratégie de sécurité / compatibilité | Points de test |
|---|---|---|
| `created_at`, `metric_history`, `recent_logs` des Jobs | Champs JSON additifs/bornés uniquement dans la réponse ; aucun ancien champ supprimé | Compatibilité liste/détails existants, 100 dernières métriques/entrées de journal |
| `POST /jobs/{id}/control` | Contrôle propriétaire JWT, table fixe d'actions/transitions côté serveur, 409 en cas d'état invalide | Auth/propriétaire, pause/resume/retry/cancel, transitions invalides |
| `GET /jobs/{id}/logs` | Contrôle propriétaire JWT, limite bornée, fin du journal uniquement | Refus inter-utilisateurs, limite/tail |
| Idempotence de pipeline | Valide une clé sûre, associe utilisateur + clé à un ID de Job déterministe, lie l'empreinte au TaskSpec, intercepte les conflits d'unicité concurrents | Rejeu du même Job, 409 sur conflit de paramètres, 422 sur clé invalide |
| Recharge / grand livre Mock | Indicateur `false` par défaut, utilisateur JWT courant, centimes entiers bornés, ID de grand livre déterministe, gestion unicité/concurrence BD | Succès/rejeu/conflit de montant différent/auth/interrupteur |
| `/deploy/inference` | Préserve `predictions`/`image`/`runtime`/`latency`/`output_shape`/`model_id`, ajouts uniquement ; ne fabrique jamais de latence de pré/post-traitement | Propriétaire, champs existants, MIME, fichier vide, limite de taille |
| Demandes de suppression de compte | Propriétaire uniquement, confirmation fixe, réutilisation idempotente des demandes en attente ; suppression instantanée désactivée par défaut | Auth, confirmation, création/requête/réutilisation/révocation, garde-fou DELETE dangereux |

Consultez `docs/mobile-testing.md` pour les résultats de régression de la branche actuelle ; les chiffres de référence historiques ne doivent pas se substituer à la vérification de la branche de publication courante.

## Constats de l'audit Socket.IO

- Point d'entrée ASGI : `app.main:asgi_app`, chemin `/socket.io`.
- Authentification à la connexion : `{ token: accessToken }` ; rejoint la salle `user:{userId}` en cas de succès.
- La charge utile de `job_subscribe`/`job_unsubscribe` est `{ job_id }`, avec vérification du propriétaire côté serveur.
- Les événements serveur liés aux tâches incluent `job:metrics`, `job:log` et `activity:updated`.

Un client WebSocket standard ne peut pas remplacer directement Socket.IO. Le MVP actuel conserve le sondage REST, s'arrête en arrière-plan et resynchronise immédiatement au retour au premier plan.
