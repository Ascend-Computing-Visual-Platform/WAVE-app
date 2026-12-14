# HarmonyOS Phone MVP Development Guide

**English** · [简体中文](i18n/zh-CN/docs/mobile-development.md) · [繁體中文](i18n/zh-TW/docs/mobile-development.md) · [日本語](i18n/ja/docs/mobile-development.md) · [Français](i18n/fr/docs/mobile-development.md) · [Español](i18n/es/docs/mobile-development.md)

## Environment baseline

| Tool | Audited version / path |
|---|---|
| DevEco Studio | `243.24978.46.36.611300`, `E:\DevEco Studio` |
| HarmonyOS SDK | `6.1.1.125`, API 24 |
| OHPM | `6.1.2.285` |
| Hvigor / plugin | `6.24.4` |
| Node / JBR | Bundled with DevEco Studio, JBR 21 |

The project uses ArkTS, ArkUI, Stage/UIAbility, Navigation, Camera Kit, Asset Store Kit, Network Kit, Image Kit, OHPM, and Hvigor Wrapper. Target SDK is `6.1.1(24)`, compatible SDK is `6.0.0(20)`, device type is `phone` only, and bundle name is `com.wavecloud.mobile`. Project skeleton and configs align with the local DevEco Empty Ability template and API 24 `d.ts` definitions.

## Opening & building

In DevEco Studio, choose **Open** and open:

```text
D:\GitHub\WAVE\repos\WAVE-app
```

> Do not open via `D:\GitHub\WAVE-app`. That path is an NTFS junction; Hvigor 6.x checks
> `fs.realpathSync.native(moduleDir) === moduleDir`, so resolving a junction to its real path causes
> `00303149 Configuration Error / Path not found`, failing module recognition and leaving Run configurations empty.

Wait for OHPM/Hvigor sync on first open. The same workflow can be reproduced from the CLI:

```powershell
cd D:\GitHub\WAVE\repos\WAVE-app
& 'E:\DevEco Studio\tools\ohpm\bin\ohpm.bat' install --all
.\hvigorw.bat test --mode module -p module=entry@default -p product=default --no-daemon
.\hvigorw.bat assembleHap --mode module -p product=default `
  -p module=entry@default -p buildMode=debug --no-daemon
```

`hvigorw.bat` reads `DEVECO_STUDIO_HOME` first and falls back locally to `E:\DevEco Studio`, using the IDE's bundled Node, JBR, SDK, and Hvigor without auto-downloading the SDK.

Build output:

```text
mobile\harmony\entry\build\default\outputs\default\entry-default-unsigned.hap
```

## Signing & devices

The repository intentionally omits `signingConfig`. For local debugging, merge the contents of `local-signing.json5` (git-ignored) into `build-profile.json5` with `products[].signingConfig` pointing to `default`; signing materials live in `D:\Doc\真·学习资料\揭榜挂帅` (`wavecloud_release.p12`, `WAVE Release Profile 2026Release.p7b`, `WAVE Release 2026.cer`). This release signing set has been verified to install on the Pura 90 emulator (HarmonyOS 6.1.1 API 24). Restore with `git checkout -- build-profile.json5` before committing. Never commit certificate private keys, passwords, profiles, or personal signing files to Git.

Alternatively, use DevEco **Project Structure / Signing Configs** to auto-generate a debug signing configuration. On the device side, run `.\scripts\run-on-emulator.ps1` to build, install, and launch in one step.

For first-time physical device acceptance, follow the manual checklist in `docs/mobile-testing.md`, paying special attention to `CAMERA` denial/retry, Surface recreation, foreground/background cleanup, offline summaries, and request cancellation.

## Demo build

`-p buildMode=demo` produces a demo package (`DEMO_MODE=true`) for recording feature showcase videos without connecting to a backend. See [Demo Build & Recording Script](demo-recording.md) for build, installation, and recording steps. Keep the `demo` entry in `buildModeSet` in the root `build-profile.json5`; be careful not to drop it when reverting local signing changes.

## Backend integration

The client calls WAVE-cloud `/api/v1` exclusively. The debug default lives in `entry/build-profile.json5`, and the debug login page allows switching server addresses. On a phone, `127.0.0.1` points to the phone itself, so integration testing must use a LAN IP or HTTPS domain reachable by the phone and retain `/api/v1`. Release login hides address switching and defaults to `https://wave-acvp-cloud.site/api/v1`; `entry/hvigorfile.ts` resolves overrides in priority order: Hvigor parameter `waveReleaseApiBaseUrl`, environment variable `WAVE_RELEASE_API_BASE_URL`, then release config default. Overrides must use HTTPS; invalid URLs fail before compilation.

- Debug builds allow LAN HTTP for local testing.
- Release builds default to `https://wave-acvp-cloud.site/api/v1`; scripts reject example domains, private/internal addresses, non-HTTPS URLs, or paths not ending in `/api/v1`. At runtime, `ApiClient.requireAllowedTransport()` additionally rejects non-HTTPS and custom address overrides.
- Ensure the phone and backend can reach each other, firewalls/gateways allow the API port, and the HTTPS certificate chain is trusted.

Before running inference, the current account must have uploaded a runnable `.onnx` file in WAVE and associated it with the chosen project. The client lists only ONNX models readable by the current user in that project, bundles no hardcoded sample models, and never generates fake predictions on failure.

## Mock ledger configuration

Simulated top-up is disabled by default. Enable it explicitly only in local dev/demo environments:

```text
COMPUTE_MOCK_GRANT_ENABLED=true
```

Keep it `false` in production. The new `/compute/account/mock-grant` uses integer cents, owner-scoped idempotency keys, and `BillingLedger`; the legacy `/compute/account/dev-grant` is gated by the same toggle. Neither connects to real payment rails or provider wallets.

## Security & coding conventions

- Define explicit ArkTS interfaces for API payloads first; do not introduce `any`/`unknown` in source code.
- Pages must never build HTTP requests, Bearer headers, or concrete service URLs directly; envelope/status/error/timeout/cancel handling is centralized in `ApiClient`.
- Passwords are used only for the active login request and cleared upon success; access tokens are stored only in Asset Store / memory.
- Preferences stores sanitized summaries only — never tokens, passwords, raw frames, full logs, or hyperparameters.
- Camera paths must stop timers/requests and release `PixelMap`/`ImageSource`/`Packer`/session/output/input on failure, system interruption, page hide, or destruction.
- Job copy must distinguish control-plane states, real Training Agent execution, and remote provider actions. Mock prices, quotes, previews, and readiness checks must never be presented as created resources.
- Run at least the relevant `pytest`, Hypium tests, and `assembleHap` on every change; run the full backend regression suite before release.
