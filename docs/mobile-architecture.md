# HarmonyOS Mobile MVP Architecture

**English** · [简体中文](i18n/zh-CN/docs/mobile-architecture.md) · [繁體中文](i18n/zh-TW/docs/mobile-architecture.md) · [日本語](i18n/ja/docs/mobile-architecture.md) · [Français](i18n/fr/docs/mobile-architecture.md) · [Español](i18n/es/docs/mobile-architecture.md)

> Target platform: HarmonyOS Phone
> Toolchain: DevEco Studio 6.1, HarmonyOS 6.1.1 / API 24, OHPM 6.1.2.285, Hvigor 6.24.4
> Project: standalone repository `Ascend-Computing-Visual-Platform/WAVE-app`

## Product scope

The first release is a mobile console and camera cloud-inference client for WAVE-cloud, covering:

- Real WAVE account login, Asset Store access-token recovery, and return-to-login on 401;
- Four bottom tabs: Home, Projects, Tasks, and Me;
- Summaries for workspaces, root-level projects, datasets, project versions, models, activity, jobs, and mock accounts;
- System image picker, bounded JPEG resizing, uploads to user-writable datasets, and recent image browsing;
- Job filtering and details: progress, current/historical metrics, loss chart, recent logs, timestamps, provider/device/cost boundaries, failure info, results, artifacts, and checkpoints;
- 6-step small-screen training wizard: real server-side template constraints, validate, quote, preview, and idempotent queued Job creation;
- Disabled-by-default, integer-cent, idempotent, auditable mock top-ups;
- Camera Kit rear preview, compressed JPEG frame capture, single-in-flight backpressure, congestion throttling, owner-scoped ONNX Runtime inference, and bounding-box overlays;
- Bounded offline summaries, disabled write actions when offline, resync on reconnect, dark-mode resources, and safe-area handling.

Out of MVP scope: recursive project folders, batch data/model uploads, Workflow Canvas, annotation, real payments, video streaming, on-device offline inference, and full classification/segmentation/tracking visualizations. Single-image dataset collection is included in MVP. Because the backend lacks an auditable test-job creation contract, "Start Test" is explicitly disabled.

## Information architecture

```text
Navigation
├── Login: dev server address, username/password, session recovery
└── Authenticated Tabs
    ├── Home: workspace, status overview, quick train/camera/image collection, attention jobs, activity
    ├── Projects: list → project detail → versions/datasets/models/jobs/image collection
    │                    ├── 6-step training wizard
    │                    └── Camera cloud inference
    ├── Tasks: project/status filters → job detail/control/results/logs
    └── Me: account, workspace, mock ledger/SKU/quote/ledger, network/privacy/build, sign out
```

`Navigation`/`NavPathStack` manages detail and workflow destinations, while `Tabs` anchors the four primary entry points.

## Layers

```mermaid
flowchart TD
  UI["ArkUI Index / InferencePanel / DatasetCollectorPanel"]
  Domain["Auth / Console / JobCreation / Inference / DatasetCollection services"]
  HTTP["Typed ApiClient: bearer, envelope, timeout, cancel, HTTPS policy"]
  Cache["SummaryCache: sanitized Preferences summaries"]
  Vault["TokenVault: Asset Store"]
  Camera["CameraFrameController + FrameCompressor"]
  Mapper["OverlayMapper pure transform"]
  API["WAVE-cloud /api/v1"]

  UI --> Domain --> HTTP --> API
  UI --> Cache
  UI --> Vault
  UI --> Camera --> Domain
  Domain --> Mapper --> UI
```

- `config/`: centralized dev API defaults; pages never hardcode specific service URLs.
- `entryability/`: Stage-model `UIAbility`.
- `pages/`: root Navigation, login, four tabs, and project/job/training-wizard destinations.
- `components/`: vertical slices for camera cloud inference and dataset image collection.
- `models/`: explicit ArkTS interfaces; zero `any`/`unknown` in source code.
- `services/`: business API orchestration; pages never instantiate `HttpRequest`.
- `security/`: Asset Store access-token lifecycle.
- `state/`: in-memory session and sanitized summary cache.
- `camera/`: runtime permissions, rear Preview/PhotoOutput, bounded JPEG re-compression, and resource cleanup.
- `inference/`: pure functions for detection bbox crop/scale/rotation/mirror/contain/cover mapping.

This project contains no Android, Kotlin, Java, or Compose implementation.

## Networking, sessions & offline mode

- Login uses `form-urlencoded`, business calls inject Bearer tokens centrally, and inference/dataset uploads use Network Kit multipart JPEG.
- `ApiClient` uniformly handles HTTP status codes, `ok/error/detail` envelopes, 401/403, 402, 404, 409, 422, connect/read timeouts, and cancellation.
- Every Network Kit request sets connect/read timeouts; hiding or destroying a page invokes `cancelAll`. Non-DEBUG builds allow HTTPS only.
- The server issues no refresh token. A real 401 clears Asset Store and in-memory session state and returns to login; the client never fakes refresh.
- Passwords are cleared after login; access tokens live only in Asset Store / memory. Error messages never expose tokens, passwords, provider credentials, or raw frames.
- After successful sync, `SummaryCache` stores sanitized user/workspace/project/job summaries. When the backend is unreachable, cache timestamps are displayed, write actions are disabled, and manual retry restores connectivity.
- Jobs sync immediately in the foreground and use single-flight 5-second polling; polling stops in the background. Plain WebSockets are never misrepresented as Socket.IO.

## Training & billing boundaries

The 6-step wizard uses only server-returned task template/model/dataset format combinations to pick an actual project, dataset, project version, and supported model; optional checkpoints list only filenames from the backend allowlist. Users then configure `epochs`/`batch`/`imgsz`/`optimizer`/`lr`/`workers` and select a local GPU Agent, local Docker, or ModelArts contract.

`/task-specs/validate`, `/compute/quote`, and `/pipelines/preview` are all real read-only control-plane calls. Upon confirmation, `/pipelines/jobs` is called with a stable user-scoped `Idempotency-Key` — replaying returns the same Job, and conflicting parameters return 409. The returned status is `queued`; the phone never auto-creates a `ComputeSession` or claims training has started.

Mock top-up accepts only bounded integer cents, verifies the current user, supports idempotent replay/conflict detection, generates a deterministic ledger ID, and is guarded by a disabled-by-default server toggle. The UI always displays: "Platform test balance only; does not represent real payments or withdrawable funds."

## Camera cloud inference

```text
User selects project / in-project ONNX model
  → Usage notice & runtime CAMERA permission grant
  → Rear Preview + PhotoOutput JPEG
  → Image Kit resize (max side ≤ 640) / re-encode quality 72
  → 5/2/1/0.5 FPS scheduler, single-in-flight upload, RTT congestion throttling
  → JWT POST /api/v1/deploy/inference
  → owner-scoped ONNX Runtime CPU
  → Structured request/model/task/image/prediction/latency response
  → Detection bbox coordinate mapping & ArkUI overlay
```

The client displays client RTT, total server latency, ONNX latency, effective FPS, uploaded/skipped frame counts, JPEG bytes, and dimensions. New frames are skipped while a previous request is still in flight. Stopping, hiding the page, destroying the Surface, or a system camera interruption stops scheduling, cancels network requests, and releases session/output/input resources. Raw frames are never persisted to disk.

`OverlayMapper` is a pure function with no UI/Camera dependencies, handling center crop, cover/contain, 0/90/180/270 rotation, horizontal mirroring, and clamping. Rear camera currently uses rotation 0 / mirror false; physical device sensor orientation and Surface behavior still require live verification.

## Permissions & privacy

Only `ohos.permission.INTERNET`, `ohos.permission.GET_NETWORK_INFO`, and `ohos.permission.CAMERA` are declared. The camera screen explains upload usage first and waits for the user to trigger system authorization; if denied, it offers retry and system settings guidance without blocking other screens.

The phone client never directly accesses databases, OBS AK/SK, provider tokens, online serving API keys, or signing private keys. High-risk remote stop actions remain bounded by server-side authorization, fixed schemas, and client-side secondary confirmation.
