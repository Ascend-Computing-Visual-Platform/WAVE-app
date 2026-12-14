# WAVE App

[English](../../../README.md) · [简体中文](../zh-CN/README.md) · **繁體中文** · [日本語](../ja/README.md) · [Français](../fr/README.md) · [Español](../es/README.md)

WAVE 的獨立 HarmonyOS 原生 Phone 用戶端。專案使用 ArkTS、ArkUI、Stage/UIAbility、Navigation、Camera Kit、Asset Store Kit、Network Kit、Image Kit、OHPM 與 Hvigor Wrapper，不含 Android 實作。後端服務由獨立的 [WAVE-cloud](https://github.com/Ascend-Computing-Visual-Platform/WAVE-cloud) 儲存庫提供。

## 已實作

| 功能 | 實作邊界 |
|---|---|
| 登入與工作階段還原 | 真實呼叫 `/api/v1/auth/login` 與 `/auth/me`；access token 僅存於 Asset Store，密碼絕不寫入磁碟 |
| 四分頁主控台 | 首頁、專案、任務、我的；支援工作區切換、活動動態、離線摘要與重新同步 |
| 專案與任務 | 真實讀取根層級專案、資料集、版本、模型與 Job；詳細資訊包含指標/loss/日誌/結果/artifact/checkpoint |
| 資料集圖片採集 | 選取本機圖片、壓縮為最長邊 ≤1920 的 JPEG、二次確認後上傳至使用者可寫入的資料集，並依目前 `preview_url` 契約瀏覽近期圖片 |
| 六步訓練精靈 | 使用伺服器端真實範本/組合與 checkpoint 白名單，執行 validate/quote/preview，確認後冪等建立 queued Job |
| Job 控制 | `pause`/`resume`/`retry`/`cancel` 為固定 schema 控制面狀態移轉；cloud stop 需經二次確認，並以後續 Provider 回寫為準 |
| Mock 帳本 | 整數分、冪等鍵、唯一 ledger id、預設關閉；並非真實付款或 Provider 儲值 |
| 相機雲端推論 | 使用者選擇專案/專案內 ONNX 模型；後置預覽；最長邊 ≤640 JPEG；5/2/1/0.5 FPS，具單一在途背壓與壅塞降速；真實 owner-scoped ONNX Runtime；偵測框疊加 |
| 安全網路層 | 集中處理 Bearer/回應封裝/狀態/錯誤/逾時/取消；401 時清除工作階段；非 DEBUG 建置僅允許 HTTPS |
| 隱私權與帳號刪除 | 首次啟動先顯示本機隱私權政策/使用者協議；同意前不讀取 Token、不連線、不申請相機權限；支援撤回同意（清除本機憑證/摘要）以及提交可稽核的帳號與資料刪除申請 |

「開始測試」目前停用，因為 WAVE 後端尚未提供可稽核的 test-job 建立/執行契約。`queued` 訓練 Job 僅表示已排入佇列，實際執行仍仰賴 Training Agent / Provider 層。

## 介面與展示建置

介面統一採用 `entry/src/main/ets/theme/WaveTheme.ets` 的設計系統（主色系取自 WAVE Logo 紫色漸層）。錄製功能展示影片時請以 `-p buildMode=demo` 建置：網路請求將由內建展示雲端回應，介面與正式建置完全一致；正式與除錯建置均不啟用。詳見 [展示建置與錄製腳本](docs/demo-recording.md)。

## 快速建置

前置條件：DevEco Studio 6.1 與 HarmonyOS API 24 SDK。若 DevEco Studio 未安裝於 `E:\DevEco Studio`，請先設定 `DEVECO_STUDIO_HOME`。

```powershell
cd D:\GitHub\WAVE\repos\WAVE-app
& 'E:\DevEco Studio\tools\ohpm\bin\ohpm.bat' install --all
.\hvigorw.bat test --mode module -p module=entry@default -p product=default --no-daemon
.\hvigorw.bat assembleHap --mode module -p product=default `
  -p module=entry@default -p buildMode=debug --no-daemon
```

於 Pura 90 模擬器上建置、安裝並啟動（等同於在 DevEco 中點擊 Run）：

```powershell
.\scripts\run-on-emulator.ps1
```

未簽章除錯用 HAP：`entry\build\default\outputs\default\entry-default-unsigned.hap`（設定簽章後，同目錄下亦會產生 `entry-default-signed.hap`）。

進行 debug Phone 串接測試時，登入頁的 API 位址必須為手機可連線的 WAVE-cloud 位址且包含 `/api/v1`。迴路位址僅於後端與用戶端位於同一裝置時有效。release 建置會隱藏自訂 API 位址、Mock 寫入與內部診斷功能，預設連線至 `https://wave-acvp-cloud.site/api/v1`；若需覆寫，請設定 `WAVE_RELEASE_API_BASE_URL`。`entry/hvigorfile.ts` 會於建置階段統一驗證並注入位址，IDE 與命令列共用；切勿將 `@param:` 預留位置直接寫入 `buildProfileFields`。

## AppGallery 發布準備

本儲存庫絕不保存 Release 憑證、Profile、密碼、審核帳號或 AGC 憑證。程式碼側檢查可直接執行：

```powershell
./scripts/release/check-repository-static.ps1
./scripts/release/run-code-linter.ps1
```

設定經發布主體確認的正式 HTTPS 後端與本機 DevEco Signing Config 後，執行 `scripts/release/build-release.ps1 -AssembleApp` 建置並驗證已簽章 APP。在完成簽章、實機測試、公開網路 HTTPS 後端、法務/資質及 AGC 人工步驟前，不得將封裝視為可提交審核狀態。

## 文件

- [API 稽核](docs/mobile-api-audit.md)
- [架構](docs/mobile-architecture.md)
- [開發指南](docs/mobile-development.md)
- [展示建置與錄製腳本](docs/demo-recording.md)
- [測試證據](docs/mobile-testing.md)
- [已知限制](docs/mobile-known-limitations.md)
- [AppGallery 發布執行指南](../../release/appgallery-release-guide.md)
- [嚴格人工操作順序](../../release/manual-actions.md)
- [發布阻塞項](../../release/release-blockers.md)
- [隱私權政策草案（zh-CN）](../../legal/privacy-policy-zh-CN.md)
- [使用者協議草案（zh-CN）](../../legal/user-agreement-zh-CN.md)
- [資料刪除指南草案（zh-CN）](../../legal/data-deletion-guide-zh-CN.md)

## 遷移說明

主應用程式由 WAVE-cloud monorepo 的 `mobile/harmony` 遷入本儲存庫；原 WAVE Camera 原型的提交歷史與 `prototype/web-preview` 網頁預覽均予以保留。資料集圖片瀏覽與上傳流程已依正式用戶端的 Asset Store 工作階段、集中網路層與 HTTPS 邊界重新實作。

目前的 HAP 尚未簽章，亦無實體 Phone / 模擬器完整驗收證據。建置通過並不代表 Camera Surface 行為、執行時期權限、簽章安裝、真實手機網路或真實雲端訓練已獲驗證。
