# HarmonyOS Mobile API Audit

**English** · [简体中文](i18n/zh-CN/docs/mobile-api-audit.md) · [繁體中文](i18n/zh-TW/docs/mobile-api-audit.md) · [日本語](i18n/ja/docs/mobile-api-audit.md) · [Français](i18n/fr/docs/mobile-api-audit.md) · [Español](i18n/es/docs/mobile-api-audit.md)

> Audit date: 2026-08-01
> App branch: `codex/migrate-harmony-console`; backend contract source: WAVE-cloud `codex/feat-harmony-mobile-mvp`
> Basis: FastAPI routes/OpenAPI, Pydantic/SQLAlchemy models, backend services and tests, and Web API client. The HarmonyOS client strictly uses `/api/v1/*`.

## Summary

WAVE-cloud already supports the Phone MVP read control plane: login/user, workspaces, root-level projects, versions, datasets, models, activity, job summaries/details/results/checkpoints, TaskSpec validation, pipeline preview/queuing, compute catalog/quoting, mock ledger, and owner-scoped ONNX Runtime single-image inference.

This branch added four categories of backend contracts to close mobile security loops:

1. Fixed-schema Job `pause`/`resume`/`retry`/`cancel` and owner-only bounded log tail;
2. User-scoped `Idempotency-Key` replay/conflict/concurrency protection on `/pipelines/jobs`;
3. Disabled-by-default, integer-cent, idempotent, unique-`BillingLedger` mock top-ups and owner ledger queries;
4. Inference upload MIME/empty-file/size validation, plus request id, model version, task type, and real total latency.

Key remaining gaps:

- Authentication issues only an access token — no refresh token, refresh API, or server-side revocation;
- Pipeline creation only persists a `queued` TrainingJob; real training still requires downstream Training Agent / ComputeSession / Provider execution layers;
- No reusable test-job creation/execution contract exists, so the mobile client does not fabricate test jobs;
- The project list returns root-level projects only by default, with no lightweight aggregate API returning all readable projects at once;
- SKU prices/inventory, provider readiness, payload previews, preflight checks, or simulations are not proof that real cloud resources were created;
- The server supports Socket.IO, but no ArkTS Socket.IO client verified on the local API 24 toolchain exists; the MVP uses 5-second foreground REST polling;
- Account deletion now provides owner-only request, query, and revoke contracts; requests enter manual review and never fabricate object-storage/backup deletion.

## Execution & truthfulness boundaries

| Capability | Current code state | Phone UI stance |
|---|---|---|
| Local Training Agent | Can authenticate, claim, and execute some training jobs | Waits for execution layer after `queued`; DB state is not proof of completed training |
| AutoDL | Has historical live acceptance pipeline | Submittable when live config is present; UI does not claim a live run occurred on its own |
| Huawei ModelArts | Has real create/status/stop/artifact pipeline | Wizard only selects contracts and queues jobs; phone never bypasses server to call Provider directly |
| Aliyun PAI | Adapter only; no real account acceptance yet | Never claim a real closed loop |
| Mock platform account | Simulated control plane | Always displays "Platform test balance only; does not represent real payments or withdrawable funds." |
| `/deploy/inference` | Real owner-scoped ONNX Runtime CPU single-image inference | Detection output fully rendered; classification/segmentation/tracking reserve structured fields only |
| FunctionGraph / partial cloud deploy | Preview / contract only | Never displayed as a published real service |

Code evidence primarily lives in `backend/app/tasks/training_agent_worker.py`, `backend/app/routers/jobs.py`, `backend/app/routers/compute.py`, `backend/app/services/compute_providers/`, `backend/app/routers/deploy.py`, and related tests.

## APIs actually used by the Phone MVP

All endpoints except login require a Bearer JWT. All authorization is enforced server-side by owner/workspace/project/dataset checks; client-side filtering is never an authorization boundary.

| Scenario | Method & path | Response / constraints |
|---|---|---|
| Login | `POST /auth/login` | `form-urlencoded`; returns access token + user; no refresh token |
| Restore user | `GET /auth/me` | Uses existing token; returns to login on 401 |
| Submit deletion request | `POST /auth/me/deletion-requests` | Current user, fixed secondary confirmation; returns request ID and `pending`/`processing` status; does not delete immediately |
| Query deletion request | `GET /auth/me/deletion-requests/latest` | Returns latest request for current user only; client displays status |
| Workspaces | `GET /workspaces/` | Workspaces, roles, and resource counts for current user |
| Root-level projects | `GET /workspaces/{slug}/projects` | Per-project read permission; excludes nested folder projects |
| Project versions | `GET /workspaces/{slug}/projects/{projectSlug}/versions` | Used in project details and training TaskSpec `version_id` |
| Datasets | `GET /datasets` | Filtered by dataset service permissions; used for project summary and image collection targets |
| Browse dataset images | `GET /datasets/{id}/browse?page_size=24` | Returns current `preview_url` and pagination; server enforces read permission |
| Single image upload | `POST /datasets/{id}/images` | Multipart JPEG; server enforces write permission and creates a pending annotation task |
| Project models | `GET /models?project_id={id}` | Training details show models; camera selects `.onnx` only |
| Recent activity | `GET /activity/?limit=10` | Job/Copilot activity summary |
| Job list / by project | `GET /jobs`, `GET /jobs?project_id={id}` | Owner-only; client filters display by project/status |
| Training Agent readiness | `GET /jobs/agent/status` | Returns only configured/online/runner/last seen; never returns Agent secret |
| Job details | `GET /jobs/{id}` | Includes created/updated/start/finish, progress, metrics/history, and available provider/device/cost/failure fields |
| Recent job logs | `GET /jobs/{id}/logs?limit=30` | Owner-only bounded tail; Agent persists latest 100 entries |
| Job result | `GET /jobs/{id}/result` | Final metrics, artifacts, output models, deployment readiness |
| Checkpoints | `GET /jobs/{id}/checkpoints` | OBS or local checkpoint metadata |
| Fixed job control | `POST /jobs/{id}/control` | `action` restricted to `pause`/`resume`/`retry`/`cancel`; invalid transitions return 409; `control_plane_only=true` |
| Cloud job stop | `POST /jobs/{id}/stop` | Only for cloud + remote job id; actual outcome follows provider callback |
| Task templates | `GET /task-templates` | Single supported source of task/model/dataset format combinations in wizard |
| TaskSpec validation | `POST /task-specs/validate` | Strict Pydantic validation and warnings; does not run training |
| Pipeline preview | `POST /pipelines/preview` | Returns control-plane plan/steps only; creates no resources |
| Idempotent queued Job | `POST /pipelines/jobs` + `Idempotency-Key` | Creates queued TrainingJob; same key + same params replays, same key + different params returns 409 |
| SKUs | `GET /compute/skus` | Includes `mock_price`, notes, `available_count`; source must be shown in UI |
| Cloud provider readiness | `GET /compute/providers/status` | Returns simulation/live mode and configured/missing config names per provider; never returns secret values |
| Mock account | `GET /compute/account` | `balance`/`frozen`/`available` cents, `mock=true` |
| Training quote | `POST /compute/quote` | Read-only reference estimate and account check; does not create a ComputeSession |
| Mock top-up | `POST /compute/account/mock-grant` | Integer cents, bounded, owner + idempotency key, ledger ID, disabled by default |
| Mock ledger | `GET /compute/account/ledger?limit=30` | Owner-only; returns ledger ID, before/after balance, timestamp, and mock flag |
| Real single-image inference | `POST /deploy/inference?model_id=...` | Multipart JPEG; owner check; real ONNX Runtime; max 20 MB |

## Backend compatibility adjustments

| Change | Security / compatibility strategy | Test points |
|---|---|---|
| Job `created_at`, `metric_history`, `recent_logs` | Additive response/bounded JSON fields only; no legacy fields removed | Legacy list/detail compatibility, latest 100 metrics/logs |
| `POST /jobs/{id}/control` | JWT owner check, fixed server-side action/transition table, 409 on invalid state | Auth/owner, pause/resume/retry/cancel, invalid transitions |
| `GET /jobs/{id}/logs` | JWT owner check, bounded limit, tail only | Cross-user denial, limit/tail |
| Pipeline idempotency | Validates safe key, maps user + key to deterministic Job ID, binds fingerprint to TaskSpec, catches concurrent unique conflicts | Replay same Job, 409 on param conflict, 422 on invalid key |
| Mock grant / ledger | Default `false` flag, current JWT user, bounded integer cents, deterministic ledger ID, DB uniqueness/concurrency handling | Success/replay/different-amount conflict/auth/toggle |
| `/deploy/inference` | Preserves legacy `predictions`/`image`/`runtime`/`latency`/`output_shape`/`model_id`, additive only; never fabricates pre/post-processing latency | Owner, legacy fields, MIME, empty file, size limit |
| Account deletion requests | Owner-only, fixed confirmation, idempotent reuse of pending requests; instant deletion disabled by default | Auth, confirmation, create/query/reuse/revoke, dangerous DELETE gate |

See `docs/mobile-testing.md` for current-branch regression results; historical baseline numbers must not substitute for current release branch verification.

## Socket.IO audit findings

- ASGI entry point: `app.main:asgi_app`, path `/socket.io`.
- Connect auth: `{ token: accessToken }`; joins `user:{userId}` room on success.
- `job_subscribe`/`job_unsubscribe` payload is `{ job_id }`, with server-side owner verification.
- Server task events include `job:metrics`, `job:log`, and `activity:updated`.

A plain WebSocket client cannot directly replace Socket.IO. The current MVP retains REST polling, stops in the background, and resyncs immediately upon returning to the foreground.
