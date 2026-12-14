# Guide de développement HarmonyOS Phone MVP

[English](../../../mobile-development.md) · [简体中文](../../zh-CN/docs/mobile-development.md) · [繁體中文](../../zh-TW/docs/mobile-development.md) · [日本語](../../ja/docs/mobile-development.md) · **Français** · [Español](../../es/docs/mobile-development.md)

## Environnement de référence

| Outil | Version / chemin audité |
|---|---|
| DevEco Studio | `243.24978.46.36.611300`, `E:\DevEco Studio` |
| HarmonyOS SDK | `6.1.1.125`, API 24 |
| OHPM | `6.1.2.285` |
| Hvigor / plugin | `6.24.4` |
| Node / JBR | Inclus avec DevEco Studio, JBR 21 |

Le projet utilise ArkTS, ArkUI, Stage/UIAbility, Navigation, Camera Kit, Asset Store Kit, Network Kit, Image Kit, OHPM et Hvigor Wrapper. Le SDK cible est `6.1.1(24)`, le SDK compatible est `6.0.0(20)`, le type d'appareil est uniquement `phone` et le nom du bundle est `com.wavecloud.mobile`. Le squelette et la configuration du projet sont alignés sur le modèle local DevEco Empty Ability et les définitions `d.ts` de l'API 24.

## Ouverture et compilation

Dans DevEco Studio, choisissez **Open** et ouvrez :

```text
D:\GitHub\WAVE\repos\WAVE-app
```

> N'ouvrez pas le projet via `D:\GitHub\WAVE-app`. Ce chemin est une jonction NTFS ; Hvigor 6.x vérifie
> `fs.realpathSync.native(moduleDir) === moduleDir`, de sorte que la résolution d'une jonction vers son chemin réel provoque
> `00303149 Configuration Error / Path not found`, empêchant la reconnaissance du module et laissant les configurations Run vides.

Attendez la synchronisation OHPM/Hvigor lors de la première ouverture. Le même flux peut être reproduit en ligne de commande :

```powershell
cd D:\GitHub\WAVE\repos\WAVE-app
& 'E:\DevEco Studio\tools\ohpm\bin\ohpm.bat' install --all
.\hvigorw.bat test --mode module -p module=entry@default -p product=default --no-daemon
.\hvigorw.bat assembleHap --mode module -p product=default `
  -p module=entry@default -p buildMode=debug --no-daemon
```

`hvigorw.bat` lit d'abord `DEVECO_STUDIO_HOME` et se replie localement sur `E:\DevEco Studio`, en utilisant les binaires Node, JBR, SDK et Hvigor fournis par l'IDE sans téléchargement automatique du SDK.

Sortie de compilation :

```text
mobile\harmony\entry\build\default\outputs\default\entry-default-unsigned.hap
```

## Signature et appareils

Le dépôt omet volontairement `signingConfig`. Pour le débogage local, fusionnez le contenu de `local-signing.json5` (ignoré par Git) dans `build-profile.json5` avec `products[].signingConfig` pointant vers `default` ; les fichiers de signature se trouvent dans `D:\Doc\真·学习资料\揭榜挂帅` (`wavecloud_release.p12`, `WAVE Release Profile 2026Release.p7b`, `WAVE Release 2026.cer`). Ce jeu de signature release a été vérifié comme installable sur l'émulateur Pura 90 (HarmonyOS 6.1.1 API 24). Restaurez avec `git checkout -- build-profile.json5` avant tout commit. Ne commitez jamais de clés privées de certificat, mots de passe, profils ou fichiers de signature personnels dans Git.

Vous pouvez également utiliser **Project Structure / Signing Configs** dans DevEco pour générer automatiquement une configuration de signature debug. Côté appareil, exécutez `.\scripts\run-on-emulator.ps1` pour compiler, installer et lancer en une seule étape.

Pour une première acceptation sur appareil physique, suivez la liste de contrôle manuelle dans `docs/mobile-testing.md`, en portant une attention particulière au refus/nouvelle tentative de `CAMERA`, à la recréation de la Surface, au nettoyage premier plan/arrière-plan, aux résumés hors ligne et à l'annulation des requêtes.

## Build de démonstration

`-p buildMode=demo` génère un paquet de démonstration (`DEMO_MODE=true`) destiné à enregistrer des vidéos de présentation sans connexion à un backend. Consultez [Build de démonstration et script d'enregistrement](demo-recording.md) pour la compilation, l'installation et l'enregistrement. Conservez l'entrée `demo` dans `buildModeSet` du fichier racine `build-profile.json5` ; veillez à ne pas la supprimer lors de la réinitialisation de la configuration de signature locale.

## Intégration backend

Le client appelle exclusivement WAVE-cloud `/api/v1`. La valeur par défaut debug réside dans `entry/build-profile.json5`, et la page de connexion debug permet de changer d'adresse serveur. Sur un téléphone, `127.0.0.1` pointe vers le téléphone lui-même : les tests d'intégration doivent donc utiliser une adresse IP LAN ou un domaine HTTPS joignable depuis le téléphone en conservant `/api/v1`. La connexion release masque le changement d'adresse et utilise par défaut `https://wave-acvp-cloud.site/api/v1` ; `entry/hvigorfile.ts` résout les surcharges par ordre de priorité : paramètre Hvigor `waveReleaseApiBaseUrl`, variable d'environnement `WAVE_RELEASE_API_BASE_URL`, puis valeur par défaut de la configuration release. Les surcharges doivent utiliser HTTPS ; toute URL invalide échoue avant la compilation.

- Les builds debug autorisent HTTP sur réseau local pour les tests locaux.
- Les builds release utilisent par défaut `https://wave-acvp-cloud.site/api/v1` ; les scripts rejettent les domaines d'exemple, adresses privées/internes, URL non HTTPS ou chemins ne se terminant pas par `/api/v1`. À l'exécution, `ApiClient.requireAllowedTransport()` rejette en outre les connexions non HTTPS et les surcharges d'adresse personnalisées.
- Assurez-vous que le téléphone et le backend peuvent communiquer entre eux, que les pare-feu/passerelles autorisent le port de l'API et que la chaîne de certificats HTTPS est fiable.

Avant de lancer une inférence, le compte courant doit avoir téléversé un fichier `.onnx` exécutable dans WAVE et l'avoir associé au projet choisi. Le client ne liste que les modèles ONNX lisibles par l'utilisateur courant dans ce projet, n'embarque aucun modèle d'exemple codé en dur et ne génère jamais de fausses prédictions en cas d'échec.

## Configuration du grand livre simulé (Mock)

La recharge simulée est désactivée par défaut. Ne l'activez explicitement que dans les environnements locaux de développement/démonstration :

```text
COMPUTE_MOCK_GRANT_ENABLED=true
```

Laissez-la à `false` en production. Le nouveau `/compute/account/mock-grant` utilise des centimes entiers, des clés d'idempotence cloisonnées par propriétaire et `BillingLedger` ; l'ancien `/compute/account/dev-grant` est protégé par le même interrupteur. Aucun des deux ne se connecte à de vrais réseaux de paiement ou portefeuilles fournisseurs.

## Conventions de sécurité et de code

- Définissez d'abord des interfaces ArkTS explicites pour les charges utiles d'API ; n'introduisez ni `any` ni `unknown` dans le code source.
- Les pages ne doivent jamais construire directement des requêtes HTTP, des en-têtes Bearer ou des URL de service concrètes ; la gestion enveloppe/statut/erreur/délai d'expiration/annulation est centralisée dans `ApiClient`.
- Les mots de passe ne servent qu'à la requête de connexion active et sont effacés en cas de succès ; les jetons d'accès sont stockés uniquement dans Asset Store / en mémoire.
- Preferences ne stocke que des résumés assainis — jamais de jetons, mots de passe, images brutes, journaux complets ou hyperparamètres.
- Les chemins caméra doivent arrêter les minuteurs/requêtes et libérer `PixelMap`/`ImageSource`/`Packer`/session/output/input en cas d'échec, d'interruption système, de masquage de page ou de destruction.
- Les textes liés aux Jobs doivent distinguer les états du plan de contrôle, l'exécution réelle du Training Agent et les actions distantes du fournisseur. Les prix simulés, devis, aperçus et vérifications de disponibilité ne doivent jamais être présentés comme des ressources créées.
- Exécutez au minimum les tests `pytest` concernés, les tests Hypium et `assembleHap` à chaque modification ; lancez la suite de régression backend complète avant toute publication.
