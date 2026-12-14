# WAVE App

**English** · [简体中文](docs/i18n/zh-CN/README.md) · [繁體中文](docs/i18n/zh-TW/README.md) · [日本語](docs/i18n/ja/README.md) · [Français](docs/i18n/fr/README.md) · [Español](docs/i18n/es/README.md)

Standalone native HarmonyOS Phone client for WAVE. Built with ArkTS, ArkUI, Stage/UIAbility, Navigation, Camera Kit, Asset Store Kit, Network Kit, Image Kit, OHPM, and Hvigor Wrapper, with no Android implementation. Backend services are provided by the separate [WAVE-cloud](https://github.com/Ascend-Computing-Visual-Platform/WAVE-cloud) repository.

## Implemented

| Feature | Implementation boundary |
|---|---|
| Login & session recovery | Real calls to `/api/v1/auth/login` and `/auth/me`; access token stored only in Asset Store, passwords never persisted to disk |
| 4-tab console | Home, Projects, Tasks, Me; supports workspace switching, activity feed, offline summaries, and resync |
| Projects & tasks | Reads real root-level projects, datasets, versions, models, and jobs; details include metrics/loss/logs/results/artifacts/checkpoints |
| Dataset image collection | Selects local images, compresses to JPEG with max side ≤1920, uploads to user-writable datasets after secondary confirmation, and browses recent images via the current `preview_url` contract |
| 6-step training wizard | Uses real server-side template/combination and checkpoint allowlists; runs validate/quote/preview and idempotently creates a queued Job upon confirmation |
| Job control | `pause`/`resume`/`retry`/`cancel` are fixed-schema control-plane transitions; cloud stop requires secondary confirmation and relies on subsequent provider callbacks |
| Mock ledger | Integer cents, idempotency key, unique ledger id, disabled by default; not real payment or provider top-up |
| Camera cloud inference | User selects project / in-project ONNX model; rear preview; JPEG max side ≤640; 5/2/1/0.5 FPS with single-in-flight backpressure and congestion throttling; real owner-scoped ONNX Runtime; bounding-box overlay |
| Secure network layer | Centralized Bearer/envelope/status/error/timeout/cancel handling; clears session on 401; enforces HTTPS on non-DEBUG builds |
| Privacy & account deletion | Displays local Privacy Policy / User Agreement on first launch; reads no tokens, makes no network calls, and requests no camera access before consent; supports withdrawing consent (clearing local credentials/summaries) and submitting auditable account & data deletion requests |

"Start Test" is currently disabled because the WAVE backend does not yet provide an auditable test-job creation/execution contract. A `queued` training Job only means the job is queued; real execution still depends on the Training Agent / Provider layer.

## UI & demo build

The UI uses a unified design system in `entry/src/main/ets/theme/WaveTheme.ets` (primary palette derived from the WAVE Logo purple gradient). To record feature showcase videos, build with `-p buildMode=demo`: network requests are answered by an embedded demo cloud with an identical UI to production builds; disabled in both release and debug builds. See [Demo Build & Recording Script](docs/demo-recording.md) for details.

## Quick build

Prerequisites: DevEco Studio 6.1 and HarmonyOS API 24 SDK. If DevEco Studio is not installed at `E:\DevEco Studio`, set `DEVECO_STUDIO_HOME` first.

```powershell
cd D:\GitHub\WAVE\repos\WAVE-app
& 'E:\DevEco Studio\tools\ohpm\bin\ohpm.bat' install --all
.\hvigorw.bat test --mode module -p module=entry@default -p product=default --no-daemon
.\hvigorw.bat assembleHap --mode module -p product=default `
  -p module=entry@default -p buildMode=debug --no-daemon
```

Build, install, and launch on the Pura 90 emulator (equivalent to clicking Run in DevEco):

```powershell
.\scripts\run-on-emulator.ps1
```

Unsigned debug HAP: `entry\build\default\outputs\default\entry-default-unsigned.hap` (once signing is configured, `entry-default-signed.hap` is produced in the same directory).

During debug Phone testing, the API address on the login screen must be a WAVE-cloud address reachable from the phone and include `/api/v1`. Loopback addresses only work when the backend and client run on the same device. Release builds hide custom API addresses, mock writes, and internal diagnostics, connecting by default to `https://wave-acvp-cloud.site/api/v1`; set `WAVE_RELEASE_API_BASE_URL` to override. `entry/hvigorfile.ts` validates and injects the address at build time across both IDE and CLI builds — do not write `@param:` placeholders directly into `buildProfileFields`.

## AppGallery release readiness

This repository never stores release certificates, profiles, passwords, review accounts, or AGC credentials. Code-side checks can be run directly:

```powershell
./scripts/release/check-repository-static.ps1
./scripts/release/run-code-linter.ps1
```

After configuring the publisher-verified production HTTPS backend and local DevEco Signing Config, run `scripts/release/build-release.ps1 -AssembleApp` to build and verify the signed APP. Do not treat the package as review-ready until signing, physical device testing, public HTTPS backend, legal/qualification steps, and manual AGC steps are all complete.

## Documentation

- [API Audit](docs/mobile-api-audit.md)
- [Architecture](docs/mobile-architecture.md)
- [Development Guide](docs/mobile-development.md)
- [Demo Build & Recording Script](docs/demo-recording.md)
- [Testing Evidence](docs/mobile-testing.md)
- [Known Limitations](docs/mobile-known-limitations.md)
- [AppGallery Release Guide](docs/release/appgallery-release-guide.md)
- [Strict Manual Action Order](docs/release/manual-actions.md)
- [Release Blockers](docs/release/release-blockers.md)
- [Privacy Policy Draft (zh-CN)](docs/legal/privacy-policy-zh-CN.md)
- [User Agreement Draft (zh-CN)](docs/legal/user-agreement-zh-CN.md)
- [Data Deletion Guide Draft (zh-CN)](docs/legal/data-deletion-guide-zh-CN.md)

## Migration notes

The main application was migrated into this repository from `mobile/harmony` in the WAVE-cloud monorepo; commit history from the original WAVE Camera prototype and the `prototype/web-preview` web preview are preserved. The dataset image browsing and upload flow has been re-implemented under the production client's Asset Store session, centralized network layer, and HTTPS boundaries.

The current HAP is unsigned and has no physical Phone / emulator full acceptance evidence. A passing build does not prove Camera Surface behavior, runtime permissions, signed installation, real mobile networking, or real cloud training.
