# HarmonyOS Phone MVP 已知限制與真實性邊界

[English](../../../mobile-known-limitations.md) · [简体中文](../../zh-CN/docs/mobile-known-limitations.md) · **繁體中文** · [日本語](../../ja/docs/mobile-known-limitations.md) · [Français](../../fr/docs/mobile-known-limitations.md) · [Español](../../es/docs/mobile-known-limitations.md)

> 狀態日期：2026-08-03。本文件明確區分已驗證、已實作（待實機驗收）、Mock、僅契約，以及受執行層阻塞的能力。

## 交付狀態

| 能力 | 狀態 | 確切邊界 |
|---|---|---|
| ArkTS/ArkUI Phone 專案 | 已建置並驗證 | API 24 嚴格編譯與 unsigned debug HAP 封裝皆通過 |
| 登入、工作階段還原、四分頁主控台 | 已實作，待實機驗收 | 呼叫真實 WAVE API；本次執行無帳號/簽章/裝置安裝證據 |
| 專案、資料集、模型、版本、活動、Job 詳細資訊 | 已實作，待實機驗收 | 讀取伺服器所屬資源；專案清單仍僅限根層級專案 |
| 單張資料集圖片採集 | 已實作，待實機驗收 | `PhotoViewPicker` 選取、有界 JPEG 轉換、owner/協作者寫入與近期圖片瀏覽；不代表 Camera Kit 拍照已獲驗證 |
| 六步訓練精靈 | 已實作（控制面） | 真實 validate/quote/preview 與冪等建立 queued Job；不代表訓練已實際執行 |
| 真實訓練 | 受 WAVE 執行層阻塞 | Queued Job 仍需已驗證的 Training Agent / 真實 Provider 後續提交與回寫 |
| 測試任務建立 | 未實作，受 WAVE 執行層阻塞 | 後端缺乏可稽核的 test-job 建立/執行契約；按鈕已停用並附原因說明 |
| Mock 餘額與模擬儲值 | Mock | 僅寫入平台測試帳本；不代表真實付款、可提領資產或 Provider 錢包 |
| Camera Kit 影格擷取與真實 ONNX 推論 | 已實作，待實機驗收 | 伺服器真實執行 owner-scoped ONNX Runtime CPU；不對特定手機硬體或模型準確率作保證 |
| 偵測框繪製 | 已實作並通過單元測試 | cover/contain、crop/scale、鏡像與旋轉之純函式通過 6/6 測試；實體 Surface 幾何對齊尚未驗收 |
| 分類 / 分割 / 追蹤 | 僅結構化契約 | 已為 Top-K、polygon/RLE 遮罩與 track id/time 預留嚴格型別；尚未實作完整視覺繪製 |
| 首次啟動隱私門檻與撤回同意 | 已實作、編譯與單元測試通過，待實機驗收 | 同意前不還原工作階段、不連線、不請求相機權限；撤回時立即中止請求並清除 Token、摘要與同意紀錄 |
| 帳號與資料刪除申請 | 已實作（API + 用戶端 UI） | 產生可供查詢的申請編號並進入人工審核；不代表物件儲存、備份或法定保留資料已遭刪除 |

## 建置與裝置

- 建置產物為 `entry-default-unsigned.hap`；儲存庫不含 `signingConfig`、憑證私鑰或密碼。
- 該次執行時的桌面環境並無實體 HarmonyOS Phone/模擬器、合法簽章材料或可用帳號，因此缺乏已簽章 HAP 安裝、啟動、權限對話框或前背景切換閃退行為之證據。
- Camera Preview Surface、相機資源競爭/系統中斷、方向切換與各式 Phone 螢幕尺寸仍須進行實機驗證。
- Wrapper 於本機預設回退至 `E:\DevEco Studio`；其他機器請設定 `DEVECO_STUDIO_HOME`。

## 工作階段、網路與離線模式

- 後端僅簽發 access token，無 refresh token、refresh API 或伺服器端撤銷端點。真實 401 會清除 Asset Store 憑證並返回登入頁。
- Debug 建置可切換手機可連線的 HTTP/HTTPS 端點；release 建置則鎖定建置階段注入的公開 HTTPS `/api/v1` URL 並隱藏位址切換器。正式網域、發布憑證與公開閘道器仍屬外部前置條件。
- 隱私權政策、使用者協議與資料刪除指南已依個人發布主體 `陳鵬宇`、8 人非公司組織團隊、公開電話與南京聯絡/登記地址起草，但仍缺少正式環境次級處理者清單、公開電子郵件與線上公開 URL——尚未達正式上架提交條件。
- Preferences 僅快取使用者、工作區、專案與 Job 摘要；絕不快取 Token、密碼、原始影格、完整日誌、超參數或指標歷史紀錄。
- 離線模式可讀取快取摘要、停用所有寫入操作、顯示快取時間戳記並支援手動重試。這並非離線訓練或裝置端推論。
- 尚未找到經 API 24 驗證的 ArkTS Socket.IO 用戶端；Job 採用前景 5 秒 REST 輪詢，進入背景即停止輪詢。

## 專案、Job 與執行

- 工作區專案 API 僅回傳根層級專案；MVP 中不會遞迴彙總巢狀資料夾內的專案。
- 行動端支援上傳單張圖片至使用者可寫入資料集；不提供批次資料/模型上傳、標註、Workflow Canvas 或模型架構編輯。
- `pause`/`resume`/`retry`/`cancel` 為伺服器端固定 schema 的控制面狀態移轉，回應標記為 `control_plane_only=true`；不得作為底層訓練程序已實際暫停或繼續之證據。
- 雲端停止會透過 Provider adapter 轉發，並於 UI 提供二次確認；實際終止狀態必須以後續 Provider/Job 狀態更新為準。
- Job 日誌僅回傳有界的近期尾端內容，且伺服器端對指標歷史紀錄與日誌皆設有最新 100 筆的上限；手機端不快取完整歷史紀錄。

## 計費與 Provider

- `COMPUTE_MOCK_GRANT_ENABLED` 預設為 `false`。即使啟用，金額亦僅限有界整數分，並透過 owner-scoped 冪等鍵與唯一 `BillingLedger` ID 進行稽核。
- SKU `mock_price`、庫存、估價、Provider 就緒狀態、預覽、前置檢查與模擬結果，均不保證真實可用性、實際價格或已建立雲端資源。
- AutoDL/ModelArts 既有後端真實管線，並不代表僅因行動端 UI 存在即自動使實機作業成功執行。PAI 仍無真實帳號驗收證據。
- Release 建置會隱藏 mock-grant 寫入控制項與內部 Provider/Training Agent 診斷資訊；Mock/模擬程式碼僅保留供 debug 與受控伺服器測試之用，不代表具備付款能力。

## 推論

- 用戶端依可設定的 5/2/1/0.5 FPS（預設 2 FPS）擷取影格，透過 Image Kit 重新壓縮為最長邊 ≤640、quality 72 的 JPEG；前次請求仍在執行中時不進行並行上傳。
- 發生 RTT 壅塞時，間隔會自適應降速至最慢 2 秒；這既非影片串流，亦非裝置端離線推論。
- 伺服器接受上限 20 MB 的非空 JPEG/PNG/WebP 檔案；解碼錯誤或 ONNX 輸入/輸出不相容將回傳真實錯誤，用戶端絕不合成固定預測結果。
- Request ID、模型版本、ONNX 延遲與伺服器總延遲皆為真實量測值。未經獨立量測的前處理與後處理分段耗時絕不偽造。
