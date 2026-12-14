# HarmonyOS Phone MVP 開發指南

[English](../../../mobile-development.md) · [简体中文](../../zh-CN/docs/mobile-development.md) · **繁體中文** · [日本語](../../ja/docs/mobile-development.md) · [Français](../../fr/docs/mobile-development.md) · [Español](../../es/docs/mobile-development.md)

## 環境基準

| 工具 | 已稽核版本 / 路徑 |
|---|---|
| DevEco Studio | `243.24978.46.36.611300`，`E:\DevEco Studio` |
| HarmonyOS SDK | `6.1.1.125`，API 24 |
| OHPM | `6.1.2.285` |
| Hvigor / plugin | `6.24.4` |
| Node / JBR | 隨附於 DevEco Studio，JBR 21 |

本專案使用 ArkTS、ArkUI、Stage/UIAbility、Navigation、Camera Kit、Asset Store Kit、Network Kit、Image Kit、OHPM 與 Hvigor Wrapper。目標 SDK 為 `6.1.1(24)`，相容 SDK 為 `6.0.0(20)`，裝置類型僅限 `phone`，套件名稱（bundle name）為 `com.wavecloud.mobile`。專案骨架與設定對齊本機 DevEco Empty Ability 範本及 API 24 `d.ts` 定義。

## 開啟與建置

在 DevEco Studio 中選擇 **Open**，並開啟：

```text
D:\GitHub\WAVE\repos\WAVE-app
```

> 請勿透過 `D:\GitHub\WAVE-app` 開啟。該路徑為 NTFS junction；Hvigor 6.x 會檢查
> `fs.realpathSync.native(moduleDir) === moduleDir`，將 junction 解析為真實路徑後會導致
> `00303149 Configuration Error / Path not found`，使模組無法辨識且 Run 組態為空。

首次開啟請等待 OHPM/Hvigor 同步。相同流程亦可透過命令列重現：

```powershell
cd D:\GitHub\WAVE\repos\WAVE-app
& 'E:\DevEco Studio\tools\ohpm\bin\ohpm.bat' install --all
.\hvigorw.bat test --mode module -p module=entry@default -p product=default --no-daemon
.\hvigorw.bat assembleHap --mode module -p product=default `
  -p module=entry@default -p buildMode=debug --no-daemon
```

`hvigorw.bat` 會優先讀取 `DEVECO_STUDIO_HOME`，未設定時於本機回退至 `E:\DevEco Studio`，直接使用 IDE 內建的 Node、JBR、SDK 與 Hvigor，不會自動下載 SDK。

建置輸出：

```text
mobile\harmony\entry\build\default\outputs\default\entry-default-unsigned.hap
```

## 簽章與裝置

儲存庫刻意省略 `signingConfig`。進行本機除錯時，請將 `local-signing.json5`（已由 Git 忽略）的內容合併至 `build-profile.json5`，並使 `products[].signingConfig` 指向 `default`；簽章材料位於 `D:\Doc\真·学习资料\揭榜挂帅`（`wavecloud_release.p12`、`WAVE Release Profile 2026Release.p7b`、`WAVE Release 2026.cer`）。這組 release 簽章已驗證可安裝至 Pura 90 模擬器（HarmonyOS 6.1.1 API 24）。提交前請使用 `git checkout -- build-profile.json5` 還原。切勿將憑證私鑰、密碼、profile 或個人簽章檔案提交至 Git。

亦可改用 DevEco **Project Structure / Signing Configs** 自動產生除錯簽章設定。在裝置端可執行 `.\scripts\run-on-emulator.ps1`，一步完成建置、安裝與啟動。

首次實機驗收請遵循 `docs/mobile-testing.md` 中的人工檢查清單，特別留意 `CAMERA` 拒絕/重試、Surface 重建、前背景資源釋放、離線摘要與請求取消。

## 展示建置

`-p buildMode=demo` 會產生展示封裝（`DEMO_MODE=true`），供無須連線後端即可錄製功能展示影片。建置、安裝與錄製步驟詳見 [展示建置與錄製腳本](demo-recording.md)。根目錄 `build-profile.json5` 中的 `buildModeSet` 須保留 `demo` 項目；還原本機簽章變更時請注意勿將其一併移除。

## 後端串接

用戶端僅呼叫 WAVE-cloud `/api/v1`。debug 預設值位於 `entry/build-profile.json5`，且 debug 登入頁支援切換伺服器位址。在手機上 `127.0.0.1` 指向手機本身，因此串接測試必須使用手機可連線的區域網路 IP 或 HTTPS 網域，並保留 `/api/v1`。release 登入頁隱藏位址切換，預設連線至 `https://wave-acvp-cloud.site/api/v1`；`entry/hvigorfile.ts` 依以下優先順序解析覆寫值：Hvigor 參數 `waveReleaseApiBaseUrl`、環境變數 `WAVE_RELEASE_API_BASE_URL`，以及 release 設定預設值。覆寫值必須使用 HTTPS；無效的 URL 將於編譯前即報錯失敗。

- Debug 建置允許區域網路 HTTP 供本機測試使用。
- Release 建置預設連線至 `https://wave-acvp-cloud.site/api/v1`；腳本會拒絕範例網域、私有/內網位址、非 HTTPS URL 或非以 `/api/v1` 結尾的路徑。於執行時期，`ApiClient.requireAllowedTransport()` 會進一步拒絕非 HTTPS 與自訂位址覆寫。
- 請確認手機與後端可互相連線、防火牆/閘道器已放行 API 連接埠，且 HTTPS 憑證鏈受信任。

執行推論前，目前帳號須先於 WAVE 上傳可執行的 `.onnx` 檔案並關聯至所選專案。用戶端僅列出目前使用者於該專案中可讀取的 ONNX 模型，不內建硬編碼範例模型，亦絕不在失敗時產生假預測結果。

## Mock 帳本設定

模擬儲值預設為停用。僅於本機開發/展示環境中明確啟用：

```text
COMPUTE_MOCK_GRANT_ENABLED=true
```

正式環境請維持 `false`。新版 `/compute/account/mock-grant` 採用整數分、owner-scoped 冪等鍵與 `BillingLedger`；舊版 `/compute/account/dev-grant` 亦受同一開關保護。兩者均不串接真實付款管道或 Provider 錢包。

## 安全與程式碼規範

- 優先為 API payload 定義明確的 ArkTS 介面；原始碼中禁止引入 `any`/`unknown`。
- 頁面不得直接組裝 HTTP 請求、Bearer 標頭或具體服務 URL；回應封裝/狀態/錯誤/逾時/取消處理均集中於 `ApiClient`。
- 密碼僅供當次登入請求使用並於成功後清除；access token 僅存於 Asset Store / 記憶體。
- Preferences 僅儲存去識別化摘要——絕不儲存 Token、密碼、原始影格、完整日誌或超參數。
- 相機路徑於發生失敗、系統中斷、頁面隱藏或銷毀時，必須停止計時器/請求並釋放 `PixelMap`/`ImageSource`/`Packer`/session/output/input。
- Job 文案須清楚區分控制面狀態、真實 Training Agent 執行與遠端 Provider 操作。Mock 價格、估價、預覽與就緒狀態檢查絕不得呈現為已建立之資源。
- 每次變更至少執行相關的 `pytest`、Hypium 測試與 `assembleHap`；發布前須執行完整後端回歸測試套件。
