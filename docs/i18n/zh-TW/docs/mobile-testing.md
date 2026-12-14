# HarmonyOS AppGallery 發布準備測試紀錄

[English](../../../mobile-testing.md) · [简体中文](../../zh-CN/docs/mobile-testing.md) · **繁體中文** · [日本語](../../ja/docs/mobile-testing.md) · [Français](../../fr/docs/mobile-testing.md) · [Español](../../es/docs/mobile-testing.md)

最新的 2.0.0 審核失敗重現與 release 驗證請見 [2026-11-19 修復紀錄](../../../release/appgallery-fixes-2026-11-19.md)。以下 2026-08-03 內容為歷史紀錄，不得作為目前版本或正式簽章封裝的通過證據。

## 個人發布主體追蹤驗證（2026-08-03）

- 隔離分支：`codex/appgallery-personal-release`
- 合併後基準：`origin/master@9f864c3`
- Bundle Name：`com.wavecloud.mobile`
- 版本：`1.0.0 (1000000)`
- 新版 unsigned debug HAP：829,179 bytes
- SHA-256：`03E1749781E9CE007DCE1E1D29544F461164835A1DE6AF050AC389ADFEEDA383`
- 裝置：HarmonyOS 6.1.0.126(SP1DEVC00E120R4P11) Phone 模擬器，x86_64

本次最終建置係透過 `hdc install -r` 在不清除應用程式資料的情況下覆蓋安裝。冷啟動停留在 `2026-08-03-v3` 隱私權同意頁面，且在同意前未還原既有登入工作階段；從該頁面可正常開啟隱私權政策與使用者協議，內文顯示個人資料處理者 `陳鵬宇`、聯絡電話及南京聯絡/登記地址，無任何未填寫之預留位置。此時 `CAMERA` 權限狀態維持 `-1`，證明首次啟動頁面未觸發相機授權。

僅於點擊「同意並繼續」後，應用程式才還原既有登入工作階段並進入行動主控台；再次強制停止並冷啟動後，v3 同意狀態與既有工作階段皆正常還原。專案分頁成功載入目前工作區與 1 個根層級專案，零錯誤發生。進入相機頁時，畫面先顯示上傳用途說明，此時 `CAMERA` 仍為 `-1`；僅在點擊「了解並請求相機權限」後，作業系統授權對話框才彈出。選擇「拒絕」後，畫面顯示「相機權限遭拒絕；主控台其他功能仍可使用」並提供修改系統設定後的重試入口，權限狀態維持 `-1`，且應用程式未閃退。

程序日誌僅記錄兩筆應用程式自有生命週期紀錄（`EntryAbility created` 與 `WAVE page loaded`），未外洩任何 Token、密碼、圖片或完整 API payload。透過 Home 鍵/重新開啟完成背景與前景切換，無任何閃退；系統日誌中同時出現的 QoS `errno=4` 項目源自模擬器系統元件，並非應用程式故障。

CodeLinter 對全部 26 個 ArkTS 檔案及專案彙總均回傳 `defects=[]`；Hypium/ArkTS 型別檢查與 debug HAP 建置皆通過。嚴格的 release 門檻如預期阻斷，唯一來自程式碼外部的建置輸入僅為真實的 `WAVE_RELEASE_API_BASE_URL` 與使用者私密簽章材料。

三份法務 HTML 文件均於真實 Chromium 390×844 檢視區下進行繪製檢查。初次檢視發現預設盒模型造成窄螢幕橫向溢位；改為 `border-box` 後，三個頁面皆測得 `clientWidth=390`、`scrollWidth=390` 與 `bodyWidth=390`，零橫向溢位。

本次執行未涵蓋允許相機後的擷取、真實圖片推論，亦未執行實體 Phone 裝置矩陣測試，且不得將模擬器 unsigned debug 結果宣稱為上架發布證據。剩餘驗收仍須具備可連線的正式 HTTPS 後端、審核帳號、使用者私密合法簽章材料、線上隱私權/協議 URL，以及實體 Phone。

---

> 驗證日期：2026-08-03
>
> 分支：`release/appgallery-readiness`
>
> WAVE-app 基準：`origin/master`@`da822f9`；WAVE-cloud 基準：`origin/dev`@`c1db36a`

## 自動化指令

```powershell
# HarmonyOS 純函式單元測試
cd D:\GitHub\WAVE-app
./scripts/release/check-repository-static.ps1
./scripts/release/run-code-linter.ps1
.\hvigorw.bat test --mode module -p module=entry@default -p product=default --no-daemon

# unsigned debug HAP
.\hvigorw.bat assembleHap --mode module -p product=default `
  -p module=entry@default -p buildMode=debug --no-daemon

# 後端全量回歸測試
cd D:\GitHub\WAVE-cloud
.\.venv\Scripts\python.exe -m pytest backend/tests -q -p no:cacheprovider

# 語法與修補檢查
.\.venv\Scripts\python.exe -m compileall -q backend/app backend/tests
git diff --check
```

## 已驗證結果

| 範圍 | 結果 | 證據 / 涵蓋率 |
|---|---|---|
| ArkTS 嚴格編譯 | 通過 | HarmonyOS 6.1.1 API 24；Camera/Network/Asset Store/Image Kit 路徑皆通過編譯 |
| release 模式編譯 | `BLOCKED` | 未提供真實 `WAVE_RELEASE_API_BASE_URL`；Wrapper 負向測試確認會立即失敗，未以範例網域偽造通過 |
| Hypium | 12/12 通過 | OverlayMapper 6、DatasetCollectionService 3、隱私權政策版本 1、記憶體內工作階段清理 1、敏感錯誤遮罩 1 |
| Huawei CodeLinter | 通過 | 全部 26 個 `entry/src/main/ets` 檔案與專案彙總均回傳 `defects=[]` |
| 靜態發布門檻 | `CODE_ONLY_PASS` | JSON/JSON5 38、Markdown 23；明確警告真實正式 URL 與簽章尚未設定 |
| OverlayMapper 涵蓋率 | lines 92.86%，functions 100%，branches 77.78% | `entry/.test/default/outputs/test/reports/inference/index.html`；測試產物不納入 Git |
| 後端全量 pytest | 596 passed，2 skipped | 結束碼 0；558 項既有相依套件棄用警告；耗時 314.10 秒 |
| 刪除申請專項 pytest | 3/3 通過 | 驗證、固定確認、建立/查詢/重用/撤銷、即時刪除預設關閉 |
| Alembic 遷移測試 | 1 passed，2 skipped | SQLite 升級/資料表存在/降級通過；因未設定 PostgreSQL/MySQL URL 而略過 |
| unsigned debug HAP | 建置通過 | 829,179 bytes；唯一的 Hvigor 警告為缺少 `signingConfig` |

最終未簽章 HAP：

```text
entry\build\default\outputs\default\entry-default-unsigned.hap
SHA-256 03E1749781E9CE007DCE1E1D29544F461164835A1DE6AF050AC389ADFEEDA383
```

## 人工 / 實機驗收檢查清單

下列項目須具備合法簽章、實體 HarmonyOS Phone、可連線的正式後端、審核帳號與使用者自有 ONNX 模型。因本機環境未滿足上述條件，故皆未標記為通過：

- 已簽章 HAP 安裝、啟動、四分頁精簡版面配置、深色模式、安全區及前背景切換閃退檢查；
- 實體 Phone 上首次允許、拒絕，以及永久拒絕後於系統設定重新啟用 `CAMERA` 權限；
- 後置相機遭其他應用程式占用、系統中斷、Surface 重建、方向切換與頁面導覽；
- 手機至 WAVE-cloud 的區域網路/HTTPS 連線、401、逾時、取消、離線摘要與手動重試；
- `PhotoViewPicker` 選取/取消、20 MB 上限、JPEG 轉換、可寫入資料集上傳與簽章預覽 URL；
- 使用者自有真實 ONNX 模型對相機 JPEG 影格回傳對應模型的預測結果，且偵測框與 Preview Surface 幾何對齊；
- 不同 Phone 裝置上的 5/2/1/0.5 FPS、最長邊 640px JPEG、單一在途背壓、RTT 壅塞降速、記憶體占用與發熱表現；
- Release 簽章、HTTPS 憑證鏈與發布封裝驗收。

## 證據解讀

Hvigor 建置成功證明目前的 ArkTS 程式碼、資源、權限與專案設定可於本機 API 24 工具鏈下完整封裝。Hypium 證明座標轉換、URL 驗證、政策版本、工作階段清理與錯誤遮罩等純邏輯於本機執行通過。CodeLinter 確認零靜態缺陷。`pytest` 證明伺服器端權限、參數驗證、冪等性、資料庫遷移與相容性回應皆通過回歸測試。

上述證據並**不**證明簽章安裝、Phone Camera Kit 生命週期、真實行動網路、真實雲端訓練、真實 Provider 計費或特定模型準確率。排隊中的 Job、估價、預覽、就緒檢查、模擬與 Mock 帳本紀錄，均非真實執行閉環之證據。
