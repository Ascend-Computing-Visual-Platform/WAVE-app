# Build de démonstration et script d'enregistrement vidéo des fonctionnalités

[English](../../../demo-recording.md) · [简体中文](../../zh-CN/docs/demo-recording.md) · [繁體中文](../../zh-TW/docs/demo-recording.md) · [日本語](../../ja/docs/demo-recording.md) · **Français** · [Español](../../es/docs/demo-recording.md)

Mis à jour le : 2026-11-14. Ce document explique le rôle du mode de compilation `demo`, la procédure de build et un scénario de démonstration prêt à être enregistré.

## 1. Qu'est-ce que le build de démonstration

`entry/build-profile.json5` définit une option de compilation `demo` (`DEMO_MODE=true`), et le fichier racine `build-profile.json5` ajoute `demo` à `buildModeSet`.

- Dans un build de démonstration, `ApiClient` n'envoie aucune requête réseau ; tous les appels `/api/v1` reçoivent une réponse de `entry/src/main/ets/demo/DemoCloud.ets` en utilisant les véritables chemins et schémas de charge utile de WAVE-cloud, avec une latence simulée réaliste.
- L'interface est identique au build de production, sans filigrane « simulé/démo » ; la page de connexion préremplit le compte de démonstration `wave_team`.
- Les ressources image proviennent du jeu d'entraînement de drones `yolo26` local de WAVE-client (`entry/src/main/resources/base/media/demo_uav_*.jpg`), et les boîtes englobantes proviennent des étiquettes YOLO correspondantes afin que l'auto-annotation et les boîtes de détection en direct s'alignent précisément sur les drones à l'image.
- Les builds `debug` et `release` conservent tous deux `DEMO_MODE=false` ; `scripts/release/check-release-readiness.ps1` impose que `DEMO_MODE` soit à `false` dans l'option de compilation release.

**Limite d'usage** : le build de démonstration est strictement réservé à l'enregistrement de vidéos de présentation des fonctionnalités. La progression de l'entraînement, les métriques, les coûts, les annotations et les résultats d'inférence affichés à l'écran sont générés par le cloud de démonstration embarqué et ne représentent ni un entraînement cloud réel, ni une facturation réelle, ni une inférence réelle. Lors de toute diffusion externe de vidéos, étiquetez-les selon les normes de preuve de l'équipe (par exemple en mentionnant clairement « Démonstration fonctionnelle ») et ne citez jamais des séquences de démonstration comme des mesures de performance réelles.

## 2. Compilation et installation

```powershell
cd D:\GitHub\WAVE\repos\WAVE-app
.\hvigorw.bat assembleHap --mode module -p product=default -p module=entry@default -p buildMode=demo --no-daemon
```

Installation sur un émulateur actif (vous pouvez aussi choisir `demo` dans le menu déroulant Build Mode de DevEco Studio et cliquer directement sur Run) :

```powershell
$hdc = 'E:\DevEco Studio\sdk\default\openharmony\toolchains\hdc.exe'
& $hdc install -r .\entry\build\default\outputs\default\entry-default-signed.hap
& $hdc shell aa start -a EntryAbility -b com.wavecloud.mobile
```

Remarque : l'état du cloud de démonstration réside en mémoire et **se réinitialise à chaque démarrage à froid** (les images nouvellement téléversées et les tâches d'entraînement créées sont effacées). Forcez l'arrêt et effectuez un lancement à froid propre de l'application avant l'enregistrement.

## 3. Scénario de démonstration principal (~3 min 30 s)

| Séquence | Minutage | Actions | Points forts visuels |
|---|---|---|---|
| ① Lancement et connexion | 0:00–0:15 | Ouvrir l'application → appuyer sur « Se connecter » (compte prérempli) | Écran de démarrage de marque, écran de connexion dégradé |
| ② Vue d'ensemble cloud | 0:15–0:30 | Pause de 3 s sur Accueil, faire défiler vers le haut | Badge cloud en ligne, compteurs projets/images/tâches, Job d'entraînement actif « Inspection de lignes électriques », activité récente |
| ③ Collecte sur le terrain | 0:30–1:05 | « Capture terrain » → « Choisir depuis l'album » (8 photos présélectionnées) → « Ajouter 8 » → « Téléverser 8 » | Coches de téléversement photo par photo (~5 s) → « Auto-annotation IA cloud en cours » (~4 s) → 8 images, 8 cibles, boîtes de petits objets superposées sur les vignettes |
| ④ Entraînement cloud en un clic | 1:05–1:35 | « Entraîner un modèle avec les nouvelles données » → appuyer sur « Suivant » à chaque étape → « Soumettre à l'entraînement cloud » → « Confirmer la soumission » | Jeu de données passé à 1 292 images ; YOLO26-S recommandé ; Ascend 910B, coût estimé ¥4.99 ; pipeline en 6 étapes |
| ⑤ Suivi d'entraînement en direct | 1:35–2:40 | Rester sur le détail du Job, faire défiler vers le bas à mi-parcours | Mise en file → Allocation Ascend 910B → Synchronisation des données → Entraînement époque par époque (anneau de progression, 6 métriques, courbes mAP/Loss en direct) → Évaluation → Export ONNX → Publication ; carte verte « Modèle publié en tant que service d'inférence cloud » |
| ⑥ Détection en direct | 2:40–3:20 | « Démarrer la détection en direct » → faire défiler en bas, appuyer sur « Démarrer » → remonter vers le viseur, basculer entre les flux vidéo « Terrain d'entraînement » / « Vue campus » / « Couloir électrique » | Nouveau modèle présélectionné (étiqueté « Dernier ») ; LIVE, 5 FPS, latence cloud ~30 ms ; détection double cible et petites cibles lointaines |
| ⑦ Conclusion | 3:20–3:35 | Retour à Accueil → « Moi » | L'activité récente affiche « Service d'inférence publié » ; l'historique de facturation reflète la dépense de cet entraînement |

Plans de coupe optionnels : vue d'ensemble des ressources et répartitions de versions de jeux de données dans « Projets » ; filtrage dans « Tâches » ; pause/reprise dans les détails du Job.

## 4. Ajustement du rythme

Les durées d'entraînement sont contrôlées par les constantes de niveau supérieur et `trainMs()` dans `DemoCloud.ets` : mise en file 2,5 s, allocation 2,2 s, synchronisation 2 s, évaluation 2,6 s, export 3 s ; l'étape d'entraînement dure `epochs × 550 ms`, bornée entre 24 et 60 secondes. Sélectionner « 50 époques » dans l'assistant ramène la phase d'entraînement à ~28 secondes pendant l'enregistrement.

La détection en direct fonctionne par défaut à 5 FPS ; le viseur effectue un zoom lent pour simuler une prise de vue à main levée. Les boîtes englobantes sont rendues avec une taille minimale de 22 vp afin que les petites cibles lointaines restent lisibles.

## 5. Fichiers associés

- `entry/src/main/ets/theme/WaveTheme.ets` : système de design (palette du logo, typographie, rayons, couleurs de statut)
- `entry/src/main/ets/components/WaveWidgets.ets` : badges de statut et composants de barre de progression
- `entry/src/main/ets/demo/DemoCloud.ets`, `DemoMedia.ets` : moteur du cloud de démonstration et index des ressources média
- `entry/src/main/ets/services/ApiClient.ets` : redirige les appels vers le cloud de démonstration lorsque `DEMO_BUILD` est activé
