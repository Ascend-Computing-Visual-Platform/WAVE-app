# HarmonyOS 移动端 API 审计

[English](../../../mobile-api-audit.md) · **简体中文** · [繁體中文](../../zh-TW/docs/mobile-api-audit.md) · [日本語](../../ja/docs/mobile-api-audit.md) · [Français](../../fr/docs/mobile-api-audit.md) · [Español](../../es/docs/mobile-api-audit.md)

> 审计日期：2026-08-01
> App 分支：`codex/migrate-harmony-console`；后端契约来源为 WAVE-cloud `codex/feat-harmony-mobile-mvp`
> 依据：FastAPI 路由/OpenAPI、Pydantic/SQLAlchemy 模型、后端服务与测试、Web API 客户端。HarmonyOS 客户端固定使用 `/api/v1/*`。

## 结论

WAVE-cloud 已能支撑 Phone MVP 的读控制面：登录/用户、工作区、根级项目、版本、数据集、模型、活动、Job 摘要/详情/结果/checkpoint、TaskSpec 校验、Pipeline 预览/排队、算力目录/试算、Mock 账本和 owner-scoped ONNX Runtime 单图推理。

本分支为移动端安全闭环补了四类后端契约：

1. 固定 schema 的 Job pause/resume/retry/cancel 与 owner-only 有界日志 tail；
2. `/pipelines/jobs` 的 user-scoped `Idempotency-Key` 重放/冲突/并发保护；
3. 默认关闭、整数分、幂等、唯一 BillingLedger 的 Mock 充值与 owner 账变；
4. 推理上传 MIME/空文件/大小校验，以及 request id、model version、task type 和真实总耗时。

仍存在的关键缺口：

- 认证只签发 access token，无 refresh token/refresh API/服务端撤销；
- Pipeline 创建只持久化 queued TrainingJob，真实训练需后续 Training Agent/ComputeSession/Provider 执行层；
- 没有可复用的 test-job 创建/执行契约，移动端不伪造测试任务；
- 项目列表默认只返回根级项目，没有一次返回所有可读项目的轻量聚合 API；
- SKU 价格/库存、Provider readiness、payload preview、preflight 或 simulation 不是真实资源已创建证据；
- 服务端有 Socket.IO，但没有在本机 API 24 工具链中验证过的 ArkTS Socket.IO 客户端，MVP 用前台 5 秒 REST 轮询。
- 账号删除现在提供 owner-only 的申请、查询和撤销契约；申请进入人工审核状态，不伪造对象存储/备份已删除。

## 执行与真实性边界

| 能力 | 代码现状 | Phone 口径 |
|---|---|---|
| 本地 Training Agent | 可认证领取/执行部分训练 | queued 后等待执行层；数据库状态不是训练完成证据 |
| AutoDL | 有历史真实验收链路 | live 配置满足时可提交；当前页面不自称本次已真实运行 |
| Huawei ModelArts | 有真实创建/查询/停止/artifact 链路 | 向导仅选契约和排队，不在手机绕过服务端直连 Provider |
| 阿里云 PAI | adapter，未完成真实账号验收 | 禁止宣称真实闭环 |
| Mock 平台账户 | 模拟控制面 | 固定显示“当前为平台测试余额，不代表真实支付或可提现资产。” |
| `/deploy/inference` | 真实 owner-scoped ONNX Runtime CPU 单图推理 | 检测输出完整渲染；分类/分割/跟踪只预留结构化字段 |
| FunctionGraph/部分云部署 | preview/contract | 不显示为已发布真实服务 |

代码证据主要位于 `backend/app/tasks/training_agent_worker.py`、`backend/app/routers/jobs.py`、`backend/app/routers/compute.py`、`backend/app/services/compute_providers/`、`backend/app/routers/deploy.py` 和相关测试。

## Phone MVP 实际使用的 API

除登录外均需 Bearer JWT。所有权限以服务端 owner/workspace/project/dataset 校验为准，客户端筛选不是授权边界。

| 场景 | 方法与路径 | 返回/限制 |
|---|---|---|
| 登录 | `POST /auth/login` | form-urlencoded；返回 access token + user；无 refresh token |
| 恢复用户 | `GET /auth/me` | 使用现有 token；401 后重新登录 |
| 提交删除申请 | `POST /auth/me/deletion-requests` | 当前用户、固定二次确认；返回请求编号和 pending/processing 状态，不立即删除 |
| 查询删除申请 | `GET /auth/me/deletion-requests/latest` | 只返回当前用户最新申请；客户端展示状态 |
| 工作区 | `GET /workspaces/` | 当前用户所属工作区/角色/资源计数 |
| 根级项目 | `GET /workspaces/{slug}/projects` | 逐项目 read 权限；不含文件夹内项目 |
| 项目版本 | `GET /workspaces/{slug}/projects/{projectSlug}/versions` | 用于项目详情和训练 TaskSpec `version_id` |
| 数据集 | `GET /datasets` | dataset service 权限筛选；用于项目摘要与图片采集目标选择 |
| 数据集图片浏览 | `GET /datasets/{id}/browse?page_size=24` | 返回当前 `preview_url` 与分页；服务端校验 read 权限 |
| 单张图片上传 | `POST /datasets/{id}/images` | multipart JPEG；服务端校验 write 权限并创建 pending 标注任务 |
| 项目模型 | `GET /models?project_id={id}` | 训练详情显示模型；摄像头只取 `.onnx` |
| 最近活动 | `GET /activity/?limit=10` | Job/Copilot 活动摘要 |
| Job 列表/项目列表 | `GET /jobs`、`GET /jobs?project_id={id}` | owner-only；客户端再按项目/状态展示筛选 |
| Training Agent readiness | `GET /jobs/agent/status` | 只返回 configured/online/runner/last seen，不返回 Agent secret |
| Job 详情 | `GET /jobs/{id}` | 含 created/updated/start/finish、progress、metrics/history、provider/device/cost/failure 可用字段 |
| 最近 Job 日志 | `GET /jobs/{id}/logs?limit=30` | owner-only 有界 tail；Agent 端持久最近 100 条 |
| Job 结果 | `GET /jobs/{id}/result` | final metrics、artifact、输出模型、deployment readiness |
| checkpoint | `GET /jobs/{id}/checkpoints` | OBS 或本地 checkpoint 元数据 |
| 固定 Job 控制 | `POST /jobs/{id}/control` | action 只能 pause/resume/retry/cancel；非法迁移 409；`control_plane_only=true` |
| 云 Job 停止 | `POST /jobs/{id}/stop` | 只对 cloud + remote job id；是否成功以 Provider 回写为准 |
| 任务模板 | `GET /task-templates` | 向导中 task/model/dataset format 唯一支持源 |
| TaskSpec 校验 | `POST /task-specs/validate` | Pydantic 严格校验与 warning；不执行训练 |
| Pipeline 预览 | `POST /pipelines/preview` | 只返回控制面计划/步骤；不创建资源 |
| 幂等 queued Job | `POST /pipelines/jobs` + `Idempotency-Key` | 创建 queued TrainingJob；同键同参数重放，同键变更参数 409 |
| SKU | `GET /compute/skus` | 含 `mock_price`、notes、available_count；来源需在 UI 显示 |
| 云 Provider readiness | `GET /compute/providers/status` | 返回 simulation/live 模式、各 Provider configured/missing 配置名；不返回密钥值 |
| Mock 账户 | `GET /compute/account` | balance/frozen/available cents，`mock=true` |
| 训练试算 | `POST /compute/quote` | 只读参考估价与当前账户判断，不创建 ComputeSession |
| Mock 充值 | `POST /compute/account/mock-grant` | 整数分、有界、owner + 幂等键、账变编号、默认关闭 |
| Mock 账变 | `GET /compute/account/ledger?limit=30` | owner-only，返回 ledger id/前后余额/时间/Mock 标识 |
| 真实单图推理 | `POST /deploy/inference?model_id=...` | multipart JPEG；owner 校验；真实 ONNX Runtime；最大 20 MB |

## 后端兼容调整

| 改动 | 安全/兼容策略 | 测试点 |
|---|---|---|
| Job `created_at`、`metric_history`、`recent_logs` | 只增加响应/有界 JSON 字段，不删除原字段 | 旧列表/详情兼容，指标/日志最近 100 条 |
| `POST /jobs/{id}/control` | JWT owner、服务端固定 action/迁移表、非法状态 409 | auth/owner、pause/resume/retry/cancel、错误迁移 |
| `GET /jobs/{id}/logs` | JWT owner、limit 有界、只返回 tail | 跨用户拒绝、limit/tail |
| Pipeline 幂等 | 校验安全 key，将 user + key 映射为确定 Job id，指纹绑定 TaskSpec，捕获并发唯一冲突 | 重放同 Job、参数冲突 409、非法 key 422 |
| Mock 充值/账变 | 配置默认 false，JWT 当前用户，整数分范围，确定 ledger id，DB 唯一性/并发处理 | 成功/重放/异额冲突/auth/开关 |
| `/deploy/inference` | 保留旧 predictions/image/runtime/latency/output_shape/model_id，只增加字段；不伪造预/后处理耗时 | owner、兼容字段、MIME、空文件、大小 |
| 账号删除申请 | owner-only、固定确认、pending 请求幂等复用；即时删除默认关闭 | auth、确认、创建/查询/复用/撤销、危险 DELETE 门禁 |

当前分支回归结果见 `docs/mobile-testing.md`；历史基线数字不得代替当前发布分支验证。

## Socket.IO 审计结果

- ASGI 入口：`app.main:asgi_app`，path 为 `/socket.io`。
- connect auth：`{ token: accessToken }`；成功后进入 `user:{userId}` 房间。
- `job_subscribe`/`job_unsubscribe` payload 为 `{ job_id }`，服务端校验 owner。
- 服务端任务事件包含 `job:metrics`、`job:log`、`activity:updated`。

普通 WebSocket 客户端不能直接替代 Socket.IO。当前 MVP 保持 REST 轮询，后台停止，回前台立即同步。
