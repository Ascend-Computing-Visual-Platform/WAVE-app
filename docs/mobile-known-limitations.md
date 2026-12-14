# HarmonyOS Phone MVP Known Limitations & Truthfulness Boundaries

**English** · [简体中文](i18n/zh-CN/docs/mobile-known-limitations.md) · [繁體中文](i18n/zh-TW/docs/mobile-known-limitations.md) · [日本語](i18n/ja/docs/mobile-known-limitations.md) · [Français](i18n/fr/docs/mobile-known-limitations.md) · [Español](i18n/es/docs/mobile-known-limitations.md)

> Status date: 2026-08-03. This document distinguishes verified, implemented (pending device acceptance), mock, contract-only, and execution-layer-blocked capabilities.

## Delivery status

| Capability | Status | Exact boundary |
|---|---|---|
| ArkTS/ArkUI Phone project | Built & verified | Strict API 24 compilation and unsigned debug HAP packaging pass |
| Login, session recovery, 4-tab console | Implemented, pending device acceptance | Calls real WAVE APIs; no account/signing/device-install evidence in this run |
| Projects, datasets, models, versions, activity, Job details | Implemented, pending device acceptance | Reads server-owned resources; project list remains root-level only |
| Single-image dataset collection | Implemented, pending device acceptance | `PhotoViewPicker` selection, bounded JPEG conversion, owner/collaborator writes, and recent image browsing; does not prove Camera Kit capture |
| 6-step training wizard | Implemented (control plane) | Real validate/quote/preview and idempotent queued Job creation; does not mean training has executed |
| Real training | Blocked by WAVE execution layer | Queued Jobs still require an authenticated Training Agent / real Provider submission & writeback |
| Test-job creation | Not implemented, blocked by WAVE execution layer | Backend lacks an auditable test-job creation/execution contract; button disabled with explanation |
| Mock balance & simulated top-up | Mock | Writes only to the platform test ledger; does not represent real payments, withdrawable assets, or provider wallets |
| Camera Kit frame capture & real ONNX inference | Implemented, pending device acceptance | Server runs real owner-scoped ONNX Runtime CPU; makes no claims for specific phone hardware or model accuracy |
| Bounding-box rendering | Implemented & unit-tested | Pure functions for cover/contain, crop/scale, mirror, and rotation pass 6/6; physical Surface geometry unverified |
| Classification / segmentation / tracking | Structured contracts only | Strict types reserved for Top-K, polygon/RLE masks, and track id/time; full visual rendering not implemented |
| First-launch privacy gate & withdrawal | Implemented, compiled & unit-tested, pending device acceptance | No session recovery, networking, or camera requests before consent; withdrawal halts requests and wipes tokens, summaries, and consent record |
| Account & data deletion request | Implemented (API + client UI) | Generates queryable request ID for manual review; does not mean object storage, backups, or legally retained records are deleted |

## Build & device

- The build artifact is `entry-default-unsigned.hap`; the repository contains no `signingConfig`, certificate private keys, or passwords.
- No physical HarmonyOS Phone/emulator, valid signing materials, or live account were available in the desktop environment for that run, so there is no evidence of signed HAP installation, launch, permission dialogs, or background/foreground crash behavior.
- Camera Preview Surface, camera contention/system interruptions, orientation changes, and varied Phone screen sizes still require physical-device verification.
- The wrapper falls back locally to `E:\DevEco Studio`; other machines should set `DEVECO_STUDIO_HOME`.

## Sessions, networking & offline mode

- The backend issues only access tokens, with no refresh token, refresh API, or server-side revocation endpoint. A real 401 wipes Asset Store credentials and returns to login.
- Debug builds can switch between phone-reachable HTTP/HTTPS endpoints; release builds pin the build-injected public HTTPS `/api/v1` URL and hide the address switcher. Production domain, release certificates, and public gateway remain external prerequisites.
- Privacy Policy, User Agreement, and Deletion Guide have been drafted for individual publisher `mratgnothing`, an 8-person unincorporated team, public phone number, and Nanjing contact/registration address, but still lack a production sub-processor list, public email, and live public URLs — not ready for final store submission.
- Preferences caches only user, workspace, project, and Job summaries; it never caches tokens, passwords, raw frames, full logs, hyperparameters, or metrics history.
- Offline mode allows reading cached summaries, disables all write operations, displays cache timestamps, and supports manual retry. It is not offline training or on-device inference.
- No ArkTS Socket.IO client verified on API 24 was found; Jobs use 5-second foreground REST polling and stop polling in the background.

## Projects, Jobs & execution

- The workspace projects API returns root-level projects only; nested folder projects are not recursively aggregated in MVP.
- Mobile supports uploading single images to user-writable datasets; batch data/model uploads, annotation, Workflow Canvas, and model architecture editing are not provided.
- `pause`/`resume`/`retry`/`cancel` are fixed-schema control-plane state transitions marked `control_plane_only=true`; they are not proof that an underlying training process paused or resumed.
- Cloud stop forwards through the provider adapter with secondary UI confirmation; actual termination must be confirmed by subsequent provider/Job status updates.
- Job logs return only a bounded recent tail, and both metric history and logs are capped at the latest 100 entries server-side; the phone does not cache full histories.

## Billing & providers

- `COMPUTE_MOCK_GRANT_ENABLED` defaults to `false`. Even when enabled, amounts are restricted to bounded integer cents audited via owner-scoped idempotency keys and unique `BillingLedger` IDs.
- SKU `mock_price`, inventory, quotes, provider readiness, previews, preflight checks, and simulations never guarantee real availability, actual prices, or created cloud resources.
- Existing backend real pipelines for AutoDL/ModelArts do not mean a live job automatically succeeded merely because the mobile UI exists. PAI still has no real account acceptance evidence.
- Release builds hide mock-grant write controls and internal Provider/Training Agent diagnostics; mock/simulation code remains only for debug and controlled server testing and does not represent payment capability.

## Inference

- The client captures frames at configurable 5/2/1/0.5 FPS (default 2 FPS), re-compressing via Image Kit to JPEG with max side ≤640 and quality 72; no concurrent uploads occur while a request is in flight.
- Under RTT congestion, the interval adaptively throttles down to 2 seconds; this is neither video streaming nor on-device offline inference.
- The server accepts non-empty JPEG/PNG/WebP files up to 20 MB; decode errors or incompatible ONNX inputs/outputs return real errors, and the client never synthesizes fixed predictions.
- Request ID, model version, ONNX latency, and total server latency are real measurements. Pre-processing and post-processing breakdowns that are not independently measured are never fabricated.
