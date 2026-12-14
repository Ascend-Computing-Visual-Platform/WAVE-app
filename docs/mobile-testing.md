# HarmonyOS AppGallery Release-Readiness Test Record

**English** · [简体中文](i18n/zh-CN/docs/mobile-testing.md) · [繁體中文](i18n/zh-TW/docs/mobile-testing.md) · [日本語](i18n/ja/docs/mobile-testing.md) · [Français](i18n/fr/docs/mobile-testing.md) · [Español](i18n/es/docs/mobile-testing.md)

For the latest 2.0.0 review-failure reproduction and release verification, see [2026-11-19 Fix Record](release/appgallery-fixes-2026-11-19.md). The 2026-08-03 content below is a historical record and cannot be used as passing evidence for the current version or a production-signed package.

## Individual publisher follow-up verification (2026-08-03)

- Isolated branch: `codex/appgallery-personal-release`
- Post-merge baseline: `origin/master@9f864c3`
- Bundle Name: `com.wavecloud.mobile`
- Version: `1.0.0 (1000000)`
- New unsigned debug HAP: 829,179 bytes
- SHA-256: `03E1749781E9CE007DCE1E1D29544F461164835A1DE6AF050AC389ADFEEDA383`
- Device: HarmonyOS 6.1.0.126(SP1DEVC00E120R4P11) Phone emulator, x86_64

The final build was installed over existing data via `hdc install -r` without clearing app data. Cold launch stopped at the `2026-08-03-v3` privacy consent screen, and the previous login session was not restored prior to consent; both Privacy Policy and User Agreement opened cleanly from the screen, showing personal information processor `mratgnothing`, contact phone, and Nanjing contact/registration address with zero unfilled placeholders. `CAMERA` permission remained `-1`, proving the first-launch screen did not trigger camera authorization.

Only after tapping "Agree & Continue" did the app restore the existing login session and enter the mobile console; after another force-stop and cold launch, both v3 consent state and the existing session restored normally. The Projects tab loaded the current workspace and 1 root-level project with zero errors. Entering the Camera screen first presented the upload usage notice with `CAMERA` still at `-1`; only after tapping "Understand & Request Camera Permission" did the OS prompt appear. Selecting "Deny" displayed "Camera permission denied; other console features remain available" along with a retry entry after updating system settings, permission stayed `-1`, and the app did not crash.

Process logs recorded only two app-owned lifecycle entries (`EntryAbility created` and `WAVE page loaded`), with no tokens, passwords, images, or full API payloads leaked. Background/foreground transitions via Home/reopen completed without crashes; concurrent QoS `errno=4` entries in system logs originated from emulator system components rather than app failures.

CodeLinter returned `defects=[]` across all 26 ArkTS files and the project summary; Hypium/ArkTS type checks and the debug HAP build all passed. Strict release gates blocked as expected, with the only external build inputs being the real `WAVE_RELEASE_API_BASE_URL` and user-private signing materials.

All three legal HTML documents were rendered in real Chromium at a 390×844 viewport. Initial inspection caught horizontal overflow from the default box model; after switching to `border-box`, all three pages measured `clientWidth=390`, `scrollWidth=390`, and `bodyWidth=390` with zero horizontal overflow.

Camera-granted capture, real image inference, and a physical Phone device matrix were not executed in this run, and emulator unsigned-debug results are not claimed as store-release evidence. Remaining acceptance still requires a reachable production HTTPS backend, review account, private valid signing materials, live privacy/agreement URLs, and a physical Phone.

---

> Verification date: 2026-08-03
>
> Branch: `release/appgallery-readiness`
>
> WAVE-app baseline: `origin/master`@`da822f9`; WAVE-cloud baseline: `origin/dev`@`c1db36a`

## Automated commands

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

## Verified results

| Scope | Result | Evidence / coverage |
|---|---|---|
| ArkTS strict compilation | Passed | HarmonyOS 6.1.1 API 24; Camera/Network/Asset Store/Image Kit paths all compiled |
| Release mode compilation | `BLOCKED` | No real `WAVE_RELEASE_API_BASE_URL` supplied; wrapper negative test confirmed immediate failure rather than faking pass with an example domain |
| Hypium | 12/12 passed | OverlayMapper 6, DatasetCollectionService 3, privacy policy version 1, in-memory session cleanup 1, sensitive error redaction 1 |
| Huawei CodeLinter | Passed | All 26 `entry/src/main/ets` files and project summary returned `defects=[]` |
| Static release gate | `CODE_ONLY_PASS` | JSON/JSON5 38, Markdown 23; explicitly warned that real production URL and signing were unconfigured |
| OverlayMapper coverage | lines 92.86%, functions 100%, branches 77.78% | `entry/.test/default/outputs/test/reports/inference/index.html`; test artifacts excluded from Git |
| Full backend pytest | 596 passed, 2 skipped | Exit code 0; 558 pre-existing dependency deprecation warnings; 314.10 s |
| Deletion-request pytest | 3/3 passed | Auth, fixed confirmation, create/query/reuse/revoke, instant delete disabled by default |
| Alembic migration tests | 1 passed, 2 skipped | SQLite upgrade/table existence/downgrade passed; PostgreSQL/MySQL URLs unconfigured so skipped |
| unsigned debug HAP | Build passed | 829,179 bytes; sole Hvigor warning was missing `signingConfig` |

Final unsigned HAP:

```text
entry\build\default\outputs\default\entry-default-unsigned.hap
SHA-256 03E1749781E9CE007DCE1E1D29544F461164835A1DE6AF050AC389ADFEEDA383
```

## Manual / physical device acceptance checklist

The following items require valid signing, a physical HarmonyOS Phone, a reachable production backend, a review account, and user-owned ONNX models. Because the local environment did not meet those conditions, none are marked passed:

- Signed HAP installation, launch, 4-tab compact layout, dark mode, safe areas, and background/foreground crash checks;
- First-time grant, denial, and permanent denial followed by re-enabling `CAMERA` in system settings on a physical Phone;
- Rear camera occupied by another app, system interruption, Surface recreation, orientation changes, and screen navigation;
- Phone-to-WAVE-cloud LAN/HTTPS, 401, timeouts, cancellation, offline summaries, and manual retry;
- `PhotoViewPicker` selection/cancel, 20 MB limit, JPEG conversion, writable dataset upload, and signed preview URLs;
- User-owned real ONNX model returning model-specific predictions on Camera JPEG frames with bboxes geometrically aligned to Preview Surface;
- 5/2/1/0.5 FPS, 640px max-side JPEG, single-in-flight backpressure, RTT congestion throttling, memory, and thermals across different Phones;
- Release signing, HTTPS certificate chain, and release-package acceptance.

## Interpretation of evidence

Hvigor success proves the current ArkTS code, resources, permissions, and project configs package cleanly under the local API 24 toolchain. Hypium proves coordinate transforms, URL validation, policy versions, session cleanup, and error redaction logic pass locally. CodeLinter confirms zero static defects. `pytest` proves server-side permissions, validation, idempotency, migrations, and compatible responses pass regression.

This evidence does **not** prove signed installation, Phone Camera Kit lifecycle, real mobile networking, real cloud training, real provider billing, or specific model accuracy. Queued jobs, quotes, previews, readiness checks, simulations, and mock ledger entries are not evidence of real execution closed loops.
