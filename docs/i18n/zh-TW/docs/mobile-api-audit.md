# HarmonyOS 行動端 API 稽核

[English](../../../mobile-api-audit.md) · [简体中文](../../zh-CN/docs/mobile-api-audit.md) · **繁體中文** · [日本語](../../ja/docs/mobile-api-audit.md) · [Français](../../fr/docs/mobile-api-audit.md) · [Español](../../es/docs/mobile-api-audit.md)

> 稽核日期：2026-08-01
> App 分支：`codex/migrate-harmony-console`；後端契約來源：WAVE-cloud `codex/feat-harmony-mobile-mvp`
> 依據：FastAPI 路由/OpenAPI、Pydantic/SQLAlchemy 模型、後端服務與測試、Web API 用戶端。HarmonyOS 用戶端嚴格使用 `/api/v1/*`。

## 摘要

WAVE-cloud 已能支撐 Phone MVP 的讀取控制面：登入/使用者、工作區、根層級專案、版本、資料集、模型、活動、Job 摘要/詳細資訊/結果/checkpoint、TaskSpec 驗證、Pipeline 預覽/排隊、算力目錄/估價、Mock 帳本與 owner-scoped ONNX Runtime 單張圖片推論。

本分支為行動端安全閉環補齊了四類後端契約：

1. 固定 schema 的 Job `pause`/`resume`/`retry`/`cancel` 與 owner-only 有界日誌尾端（tail）；
2. `/pipelines/jobs` 的 user-scoped `Idempotency-Key` 重放/衝突/並行保護；
3. 預設關閉、整數分、冪等、唯一 `BillingLedger` 的 Mock 儲值與 owner 帳本查詢；
4. 推論上傳的 MIME/空檔案/大小驗證，以及 request id、model version、task type 與真實總延遲。

仍存在的主要缺口：

- 驗證僅簽發 access token，無 refresh token、refresh API 或伺服器端撤銷機制；
- Pipeline 建立僅持久化 `queued` 狀態的 TrainingJob，真實訓練仍需下游 Training Agent / ComputeSession / Provider 執行層；
- 尚無可重用的 test-job 建立/執行契約，因此行動端不偽造測試任務；
- 專案清單預設僅回傳根層級專案，尚無一次回傳所有可讀專案的輕量彙總 API；
- SKU 價格/庫存、Provider 就緒狀態、payload 預覽、前置檢查（preflight）或模擬（simulation），皆非真實雲端資源已建立的證據；
- 伺服器支援 Socket.IO，但目前尚無在本機 API 24 工具鏈上驗證通過的 ArkTS Socket.IO 用戶端；MVP 採用前景 5 秒 REST 輪詢；
- 帳號刪除目前已提供 owner-only 的申請、查詢與撤銷契約；申請會進入人工審核狀態，絕不偽造物件儲存/備份已刪除。

## 執行與真實性邊界

| 能力 | 目前程式碼狀態 | Phone UI 立場 |
|---|---|---|
| 本機 Training Agent | 可驗證、領取並執行部分訓練任務 | `queued` 後等待執行層；資料庫狀態不代表訓練已完成 |
| AutoDL | 具備歷史真實環境驗收管線 | 具真實設定時可提交；UI 不自行宣稱本次已真實執行 |
| Huawei ModelArts | 具備真實建立/查詢/停止/artifact 管線 | 精靈僅選取契約並排隊；手機絕不繞過伺服器直連 Provider |
| 阿里雲 PAI | 僅具 adapter，尚未完成真實帳號驗收 | 禁止宣稱達成真實閉環 |
| Mock 平台帳戶 | 模擬控制面 | 固定顯示「目前為平台測試餘額，不代表真實付款或可提領資產。」 |
| `/deploy/inference` | 真實 owner-scoped ONNX Runtime CPU 單張圖片推論 | 偵測輸出完整繪製；分類/分割/追蹤僅預留結構化欄位 |
| FunctionGraph / 部分雲端部署 | 僅預覽 / 契約 | 不得顯示為已發布的真實服務 |

程式碼證據主要位於 `backend/app/tasks/training_agent_worker.py`、`backend/app/routers/jobs.py`、`backend/app/routers/compute.py`、`backend/app/services/compute_providers/`、`backend/app/routers/deploy.py` 及相關測試。

## Phone MVP 實際使用的 API

除登入外皆須攜帶 Bearer JWT。所有授權均由伺服器端依 owner/workspace/project/dataset 檢查強制執行；用戶端篩選絕非授權邊界。

| 情境 | 方法與路徑 | 回應 / 限制 |
|---|---|---|
| 登入 | `POST /auth/login` | `form-urlencoded`；回傳 access token + user；無 refresh token |
| 還原使用者 | `GET /auth/me` | 使用既有 token；遇到 401 返回登入頁 |
| 提交刪除申請 | `POST /auth/me/deletion-requests` | 僅限目前使用者、固定二次確認；回傳請求編號與 `pending`/`processing` 狀態，不立即刪除 |
| 查詢刪除申請 | `GET /auth/me/deletion-requests/latest` | 僅回傳目前使用者的最新申請；用戶端顯示狀態 |
| 工作區 | `GET /workspaces/` | 目前使用者的工作區、角色與資源計數 |
| 根層級專案 | `GET /workspaces/{slug}/projects` | 逐專案檢查 read 權限；不含巢狀資料夾內專案 |
| 專案版本 | `GET /workspaces/{slug}/projects/{projectSlug}/versions` | 用於專案詳細資訊與訓練 TaskSpec 的 `version_id` |
| 資料集 | `GET /datasets` | 依 dataset service 權限篩選；用於專案摘要與圖片採集目標選取 |
| 瀏覽資料集圖片 | `GET /datasets/{id}/browse?page_size=24` | 回傳目前 `preview_url` 與分頁資訊；伺服器端強制檢查 read 權限 |
| 單張圖片上傳 | `POST /datasets/{id}/images` | Multipart JPEG；伺服器端強制檢查 write 權限並建立 pending 標註任務 |
| 專案模型 | `GET /models?project_id={id}` | 訓練詳細資訊顯示模型；相機僅選取 `.onnx` |
| 近期活動 | `GET /activity/?limit=10` | Job/Copilot 活動摘要 |
| Job 清單 / 依專案篩選 | `GET /jobs`、`GET /jobs?project_id={id}` | Owner-only；用戶端依專案/狀態進行顯示篩選 |
| Training Agent 就緒狀態 | `GET /jobs/agent/status` | 僅回傳 configured/online/runner/last seen；絕不回傳 Agent secret |
| Job 詳細資訊 | `GET /jobs/{id}` | 包含 created/updated/start/finish、進度、指標/歷史紀錄，以及可用的 provider/device/cost/failure 欄位 |
| 近期 Job 日誌 | `GET /jobs/{id}/logs?limit=30` | Owner-only 有界尾端；Agent 端持久化最新 100 筆 |
| Job 結果 | `GET /jobs/{id}/result` | 最終指標、artifacts、輸出模型、部署就緒狀態 |
| Checkpoints | `GET /jobs/{id}/checkpoints` | OBS 或本機 checkpoint 中繼資料 |
| 固定 Job 控制 | `POST /jobs/{id}/control` | `action` 僅限 `pause`/`resume`/`retry`/`cancel`；無效狀態移轉回傳 409；`control_plane_only=true` |
| 雲端 Job 停止 | `POST /jobs/{id}/stop` | 僅適用於 cloud + remote job id；實際結果以後續 Provider 回呼為準 |
| 任務範本 | `GET /task-templates` | 精靈中 task/model/dataset format 支援組合的唯一來源 |
| TaskSpec 驗證 | `POST /task-specs/validate` | 嚴格 Pydantic 驗證與警告；不執行訓練 |
| Pipeline 預覽 | `POST /pipelines/preview` | 僅回傳控制面計畫/步驟；不建立資源 |
| 冪等 queued Job | `POST /pipelines/jobs` + `Idempotency-Key` | 建立 queued TrainingJob；同鍵同參數重放，同鍵不同參數回傳 409 |
| SKU | `GET /compute/skus` | 含 `mock_price`、notes、`available_count`；UI 須標示來源 |
| 雲端 Provider 就緒狀態 | `GET /compute/providers/status` | 回傳各 Provider 的 simulation/live 模式及已設定/缺少的設定名稱；絕不回傳金鑰值 |
| Mock 帳戶 | `GET /compute/account` | `balance`/`frozen`/`available`（單位：分），`mock=true` |
| 訓練估價 | `POST /compute/quote` | 唯讀參考估價與帳戶檢查；不建立 ComputeSession |
| Mock 儲值 | `POST /compute/account/mock-grant` | 整數分、有界限、owner + 冪等鍵、帳本編號、預設關閉 |
| Mock 帳本 | `GET /compute/account/ledger?limit=30` | Owner-only；回傳 ledger ID、異動前後餘額、時間戳記與 Mock 旗標 |
| 真實單張圖片推論 | `POST /deploy/inference?model_id=...` | Multipart JPEG；owner 檢查；真實 ONNX Runtime；上限 20 MB |

## 後端相容性調整

| 變更項目 | 安全 / 相容性策略 | 測試重點 |
|---|---|---|
| Job `created_at`、`metric_history`、`recent_logs` | 僅新增回應與有界 JSON 欄位；不移除既有欄位 | 舊版清單/詳細資訊相容性、最新 100 筆指標/日誌 |
| `POST /jobs/{id}/control` | JWT owner 檢查、伺服器端固定 action/狀態移轉表、無效狀態回傳 409 | 驗證/owner、pause/resume/retry/cancel、無效移轉 |
| `GET /jobs/{id}/logs` | JWT owner 檢查、limit 有界限、僅回傳尾端 | 跨使用者拒絕、limit/tail |
| Pipeline 冪等性 | 驗證安全 key，將 user + key 映射為確定性 Job ID，指紋綁定 TaskSpec，攔截並行唯一性衝突 | 重放相同 Job、參數衝突 409、無效 key 422 |
| Mock 儲值 / 帳本 | 預設 `false` 旗標、目前 JWT 使用者、有界整數分、確定性 ledger ID、資料庫唯一性/並行處理 | 成功/重放/異額衝突/驗證/開關 |
| `/deploy/inference` | 保留既有 `predictions`/`image`/`runtime`/`latency`/`output_shape`/`model_id`，採純新增方式；絕不偽造前/後處理延遲 | Owner、相容欄位、MIME、空檔案、大小限制 |
| 帳號刪除申請 | Owner-only、固定確認、冪等重用 pending 申請；即時刪除預設關閉 | 驗證、確認、建立/查詢/重用/撤銷、危險 DELETE 門檻 |

目前分支的回歸測試結果請見 `docs/mobile-testing.md`；歷史基準數據不得取代目前發布分支的驗證結果。

## Socket.IO 稽核結果

- ASGI 進入點：`app.main:asgi_app`，路徑 `/socket.io`。
- 連線驗證：`{ token: accessToken }`；成功後加入 `user:{userId}` 房間。
- `job_subscribe`/`job_unsubscribe` payload 為 `{ job_id }`，並由伺服器端進行 owner 驗證。
- 伺服器任務事件包含 `job:metrics`、`job:log` 與 `activity:updated`。

一般 WebSocket 用戶端無法直接取代 Socket.IO。目前 MVP 維持 REST 輪詢，進入背景時停止，返回前景時立即重新同步。
