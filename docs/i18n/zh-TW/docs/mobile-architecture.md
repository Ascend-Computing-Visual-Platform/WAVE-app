# HarmonyOS 行動端 MVP 架構

[English](../../../mobile-architecture.md) · [简体中文](../../zh-CN/docs/mobile-architecture.md) · **繁體中文** · [日本語](../../ja/docs/mobile-architecture.md) · [Français](../../fr/docs/mobile-architecture.md) · [Español](../../es/docs/mobile-architecture.md)

> 目標平台：HarmonyOS Phone
> 工具鏈：DevEco Studio 6.1、HarmonyOS 6.1.1 / API 24、OHPM 6.1.2.285、Hvigor 6.24.4
> 專案：獨立儲存庫 `Ascend-Computing-Visual-Platform/WAVE-app`

## 產品範圍

首版為 WAVE-cloud 的手機主控台與相機雲端推論用戶端，涵蓋以下功能：

- 真實 WAVE 帳號登入、Asset Store access token 還原與 401 返回登入頁；
- 四個底部 Tab：首頁、專案、任務、我的；
- 工作區、根層級專案、資料集、專案版本、模型、活動、Job 與 Mock 帳戶摘要；
- 系統圖片選取器、有界 JPEG 縮放轉換、上傳至使用者可寫入資料集與近期圖片瀏覽；
- Job 篩選與詳細資訊：進度、目前/歷史指標、loss 折線圖、近期日誌、時間戳記、Provider/裝置/費用邊界、失敗資訊、結果、artifacts 與 checkpoints；
- 六步小螢幕訓練精靈：伺服器端真實範本限制、validate、quote、preview 與冪等建立 queued Job；
- 預設關閉、整數分、冪等且可稽核的 Mock 儲值；
- Camera Kit 後置預覽、壓縮 JPEG 影格擷取、單一在途背壓、壅塞降速、owner-scoped ONNX Runtime 推論與偵測框疊加；
- 有界離線摘要、離線時停用寫入操作、恢復連線時重新同步、深色模式資源與安全區處理。

不在 MVP 範圍內的功能：遞迴專案資料夾、批次資料/模型上傳、Workflow Canvas、標註、真實付款、影片串流、裝置端離線推論，以及完整的分類/分割/追蹤視覺化。單張資料集圖片採集已納入 MVP。由於後端缺乏可稽核的 test-job 建立契約，「開始測試」明確停用。

## 資訊架構

```text
Navigation
├── 登入：開發伺服器位址、使用者名稱/密碼、工作階段還原
└── 登入後 Tabs
    ├── 首頁：工作區、狀態總覽、快捷訓練/相機/圖片採集、需關注 Job、活動
    ├── 專案：清單 → 專案詳細資訊 → 版本/資料集/模型/Job/圖片採集
    │                    ├── 六步訓練精靈
    │                    └── 相機雲端推論
    ├── 任務：專案/狀態篩選 → Job 詳細資訊/控制/結果/日誌
    └── 我的：帳號、工作區、Mock 帳本/SKU/估價/帳務紀錄、網路/隱私權/建置、登出
```

`Navigation`/`NavPathStack` 負責管理詳細資訊與流程頁面，`Tabs` 固定承載四個主要入口。

## 分層架構

```mermaid
flowchart TD
  UI["ArkUI Index / InferencePanel / DatasetCollectorPanel"]
  Domain["Auth / Console / JobCreation / Inference / DatasetCollection 服務層"]
  HTTP["強型別 ApiClient：Bearer、封包、逾時、取消、HTTPS 原則"]
  Cache["SummaryCache：去識別化 Preferences 摘要"]
  Vault["TokenVault：Asset Store"]
  Camera["CameraFrameController + FrameCompressor"]
  Mapper["OverlayMapper 純函式座標轉換"]
  API["WAVE-cloud /api/v1"]

  UI --> Domain --> HTTP --> API
  UI --> Cache
  UI --> Vault
  UI --> Camera --> Domain
  Domain --> Mapper --> UI
```

- `config/`：集中管理開發 API 預設值；頁面不硬編碼具體服務 URL。
- `entryability/`：Stage 模型 `UIAbility`。
- `pages/`：根層級 Navigation、登入、四個 Tab，以及專案/Job/訓練精靈目的地頁面。
- `components/`：相機雲端推論與資料集圖片採集的垂直切片元件。
- `models/`：明確定義的 ArkTS 介面；原始碼不含任何 `any`/`unknown`。
- `services/`：業務 API 編排；頁面不直接實例化 `HttpRequest`。
- `security/`：Asset Store access token 生命週期管理。
- `state/`：記憶體內工作階段與去識別化摘要快取。
- `camera/`：執行時期權限、後置 Preview/PhotoOutput、有界 JPEG 重新壓縮與資源釋放。
- `inference/`：用於偵測框（detection bbox）裁切/縮放/旋轉/鏡像/contain/cover 座標映射的純函式。

本專案不含任何 Android、Kotlin、Java 或 Compose 實作。

## 網路、工作階段與離線模式

- 登入採用 `form-urlencoded`，業務請求統一注入 Bearer token，推論與資料集圖片上傳則使用 Network Kit multipart JPEG。
- `ApiClient` 統一處理 HTTP 狀態碼、`ok/error/detail` 回應封裝、401/403、402、404、409、422、連線/讀取逾時與請求取消。
- 所有 Network Kit 請求皆設定連線/讀取逾時；頁面隱藏或銷毀時呼叫 `cancelAll`。非 DEBUG 建置僅允許 HTTPS。
- 伺服器不簽發 refresh token。真實 401 會清除 Asset Store 與記憶體內工作階段狀態並返回登入頁；用戶端絕不偽造更新（refresh）。
- 密碼於登入後即清除；access token 僅存於 Asset Store / 記憶體中。錯誤訊息絕不洩露 Token、密碼、Provider 憑證或原始影格。
- 同步成功後，`SummaryCache` 儲存去識別化的使用者/工作區/專案/Job 摘要。當後端無法連線時，顯示快取時間戳記、停用寫入操作，並可透過手動重試恢復連線。
- Job 於前景立即同步並執行單一在途（single-flight）5 秒輪詢；進入背景即停止輪詢。絕不將一般 WebSocket 冒充為 Socket.IO。

## 訓練與計費邊界

六步精靈僅採用伺服器回傳的任務範本/模型/資料集格式組合，以選取實際專案、資料集、專案版本與受支援模型；選用的 checkpoint 亦僅列出後端白名單中的檔案名稱。接著使用者可設定 `epochs`/`batch`/`imgsz`/`optimizer`/`lr`/`workers`，並選擇本機 GPU Agent、local Docker 或 ModelArts 契約。

`/task-specs/validate`、`/compute/quote` 與 `/pipelines/preview` 皆為真實的唯讀控制面呼叫。確認後，將以穩定的 user-scoped `Idempotency-Key` 呼叫 `/pipelines/jobs`——重放會回傳同一個 Job，參數衝突則回傳 409。回傳狀態為 `queued`；手機端不會自動建立 `ComputeSession` 或宣稱訓練已開始。

Mock 儲值僅接受有界整數分、驗證目前使用者、支援冪等重放/衝突偵測、產生確定性 ledger ID，並受預設關閉的伺服器開關保護。UI 固定顯示：「目前為平台測試餘額，不代表真實付款或可提領資產。」

## 相機雲端推論

```text
使用者選取專案 / 專案內 ONNX 模型
  → 用途說明與執行時期 CAMERA 權限授權
  → 後置 Preview + PhotoOutput JPEG
  → Image Kit 縮放（最長邊 ≤ 640）/ 重新編碼 quality 72
  → 5/2/1/0.5 FPS 排程、單一在途上傳、RTT 壅塞降速
  → JWT POST /api/v1/deploy/inference
  → owner-scoped ONNX Runtime CPU
  → request/model/task/image/prediction/latency 結構化回應
  → 偵測框座標映射與 ArkUI 疊加
```

用戶端會顯示用戶端 RTT、伺服器總延遲、ONNX 延遲、有效 FPS、上傳/跳過影格數、JPEG 位元組大小與解析度尺寸。前一個請求尚未完成時將跳過新影格。停止推論、隱藏頁面、銷毀 Surface 或發生系統相機中斷時，會立即停止排程、取消網路請求並釋放 session/output/input 資源。原始影格絕不寫入磁碟。

`OverlayMapper` 為不依賴 UI/Camera 的純函式，處理中心裁切（center crop）、cover/contain、0/90/180/270 旋轉、水平鏡像與邊界夾限（clamping）。目前後置相機採用 rotation 0 / mirror false；實體裝置感測器方向與 Surface 行為仍需實機驗證。

## 權限與隱私

僅宣告 `ohos.permission.INTERNET`、`ohos.permission.GET_NETWORK_INFO` 與 `ohos.permission.CAMERA`。相機頁會先說明上傳用途，待使用者主動觸發系統授權；若遭拒絕，則提供重試與系統設定指引，且不阻斷其他頁面功能。

手機用戶端絕不直接存取資料庫、OBS AK/SK、Provider Token、線上服務 API key 或簽章私鑰。高風險遠端停止操作仍受伺服器端授權、固定 schema 與用戶端二次確認的嚴格約束。
