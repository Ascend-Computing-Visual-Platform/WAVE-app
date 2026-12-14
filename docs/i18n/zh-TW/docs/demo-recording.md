# 展示建置與功能影片錄製腳本

[English](../../../demo-recording.md) · [简体中文](../../zh-CN/docs/demo-recording.md) · **繁體中文** · [日本語](../../ja/docs/demo-recording.md) · [Français](../../fr/docs/demo-recording.md) · [Español](../../es/docs/demo-recording.md)

更新日期：2026-11-14。本文件說明 `demo` 建置模式的用途、建置方式，以及一條可直接照著錄製的核心展示流程。

## 1. 什麼是展示建置

`entry/build-profile.json5` 定義了 `demo` 建置選項（`DEMO_MODE=true`），且根目錄 `build-profile.json5` 已將 `demo` 加入 `buildModeSet`。

- 在展示建置中，`ApiClient` 不會發出任何網路請求；所有 `/api/v1` 呼叫均由 `entry/src/main/ets/demo/DemoCloud.ets` 依真實的 WAVE-cloud 路徑與資料結構回應，並搭配貼近真實情境的模擬延遲。
- 介面與正式建置完全一致，不含任何「模擬/展示」浮水印；登入頁已預填展示帳號 `wave_team`。
- 圖片素材取自本機 WAVE-client 的 `yolo26` 無人機訓練集（`entry/src/main/resources/base/media/demo_uav_*.jpg`），邊界框則取自對應的 YOLO 標籤，因此自動標註與即時辨識框皆能精準對齊畫面中的無人機。
- `debug` 與 `release` 建置均維持 `DEMO_MODE=false`；`scripts/release/check-release-readiness.ps1` 會強制檢查 release 建置選項中的 `DEMO_MODE` 必須為 `false`。

**使用邊界**：展示建置僅限用於錄製功能展示影片。畫面中顯示的訓練進度、指標、費用、標註與推論結果皆由內建展示雲端產生，不代表已發生真實雲端訓練、計費或推論。對外發布影片時，請依團隊證據規範明確標註（例如標示「功能展示」），切勿將展示畫面當作實測基準數據引用。

## 2. 建置與安裝

```powershell
cd D:\GitHub\WAVE\repos\WAVE-app
.\hvigorw.bat assembleHap --mode module -p product=default -p module=entry@default -p buildMode=demo --no-daemon
```

安裝至已啟動的模擬器（亦可於 DevEco Studio 的 Build Mode 下拉選單選擇 `demo` 後直接點擊 Run）：

```powershell
$hdc = 'E:\DevEco Studio\sdk\default\openharmony\toolchains\hdc.exe'
& $hdc install -r .\entry\build\default\outputs\default\entry-default-signed.hap
& $hdc shell aa start -a EntryAbility -b com.wavecloud.mobile
```

注意：展示雲端狀態僅存於記憶體中，**每次冷啟動皆會重設**（新上傳的圖片與新建的訓練任務均會清空）。正式錄製前請先強制停止並重新冷啟動應用程式。

## 3. 核心展示流程（約 3 分 30 秒）

| 段落 | 時間 | 操作 | 畫面亮點 |
|---|---|---|---|
| ① 啟動與登入 | 0:00–0:15 | 開啟 App → 點擊「登入」（帳號已預填） | 品牌啟動頁、漸層登入頁 |
| ② 雲端協同總覽 | 0:15–0:30 | 於首頁停留 3 秒，向上滑動 | 雲端線上標記、專案/圖片/任務計數、進行中的「輸電線路巡檢」訓練任務、近期活動 |
| ③ 現場採集 | 0:30–1:05 | 「現場採集」→「從相簿選取」（已預選 8 張照片）→「新增 8 張」→「上傳 8 張」 | 逐張照片上傳打勾（約 5 秒）→「雲端 AI 自動標註中」（約 4 秒）→ 8 張圖片、8 個目標，小目標框疊加於縮圖上 |
| ④ 一鍵雲端訓練 | 1:05–1:35 | 「以新資料訓練模型」→ 連續點擊「下一步」→「提交至雲端訓練」→「確認提交」 | 資料集更新為 1,292 張圖片；推薦 YOLO26-S；Ascend 910B，預估費用 ¥4.99；6 階段執行管線 |
| ⑤ 訓練即時監控 | 1:35–2:40 | 停留於任務詳細資訊，中途向下滑動 | 排隊 → 分配 Ascend 910B → 同步資料 → 逐輪訓練（進度環、6 項指標、即時 mAP/Loss 曲線）→ 評估 → 匯出 ONNX → 發布；綠色「模型已發布為雲端推論服務」卡片 |
| ⑥ 即時辨識 | 2:40–3:20 | 「開始即時辨識」→ 滑至底部點擊「開始辨識」→ 滑回取景器，依序切換影片來源「訓練場」/「園區遠景」/「電力走廊」 | 自動選取新模型（標示「最新」）；LIVE、5 FPS、雲端延遲約 30 ms；雙目標與遠距小目標偵測 |
| ⑦ 收尾 | 3:20–3:35 | 返回首頁 →「我的」 | 近期活動顯示「推論服務已發布」；帳單紀錄反映本次訓練支出 |

選用補鏡畫面：「專案」頁的資源總覽與資料集版本劃分；「任務」頁的篩選功能；任務詳細資訊中的暫停/繼續。

## 4. 節奏調整

訓練耗時由 `DemoCloud.ets` 的頂層常數與 `trainMs()` 控制：排隊 2.5 秒、分配 2.2 秒、同步 2 秒、評估 2.6 秒、匯出 3 秒；訓練階段時長為 `epochs × 550 ms`，並限制在 24–60 秒之間。錄製時於精靈中選擇「50 輪」，即可將訓練階段縮短至約 28 秒。

即時辨識預設為 5 FPS；取景器會緩慢拉近以模擬手持拍攝。偵測框最小以 22 vp 繪製，確保遠距小目標依然清晰可辨。

## 5. 相關檔案

- `entry/src/main/ets/theme/WaveTheme.ets`：設計系統（Logo 色盤、字級、圓角、狀態色）
- `entry/src/main/ets/components/WaveWidgets.ets`：狀態標籤與進度條元件
- `entry/src/main/ets/demo/DemoCloud.ets`、`DemoMedia.ets`：展示雲端引擎與媒體素材索引
- `entry/src/main/ets/services/ApiClient.ets`：於啟用 `DEMO_BUILD` 時將呼叫轉交至展示雲端
