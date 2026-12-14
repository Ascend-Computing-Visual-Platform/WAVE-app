# 演示构建与功能视频录制脚本

[English](../../../demo-recording.md) · **简体中文** · [繁體中文](../../zh-TW/docs/demo-recording.md) · [日本語](../../ja/docs/demo-recording.md) · [Français](../../fr/docs/demo-recording.md) · [Español](../../es/docs/demo-recording.md)

更新日期：2026-11-14。本文说明 `demo` 构建模式的用途、构建方法和一条可直接照着录制的核心展示流程。

## 1. 演示构建是什么

`entry/build-profile.json5` 新增了 `demo` 构建选项（`DEMO_MODE=true`），根目录 `build-profile.json5` 的 `buildModeSet` 增加了 `demo`。

- 演示构建里，`ApiClient` 不发出任何网络请求，所有 `/api/v1` 调用由 `entry/src/main/ets/demo/DemoCloud.ets` 按 WAVE-cloud 的真实路径和数据结构应答，并带有接近真实的网络耗时。
- 界面与正式构建完全相同，没有任何"模拟/演示"字样；登录页预填演示账号 `wave_team`。
- 图片素材来自 WAVE-client 本地 yolo26 无人机训练集（`entry/src/main/resources/base/media/demo_uav_*.jpg`），标注框取自同名 YOLO 标签，所以自动标注和实时识别的框能与画面中的无人机对齐。
- `debug` 与 `release` 构建均为 `DEMO_MODE=false`；`scripts/release/check-release-readiness.ps1` 会检查 release 选项里 `DEMO_MODE` 必须为 false。

**用途边界**：演示构建只用于录制功能展示视频。画面里的训练进度、指标、费用、标注和识别结果都由内置演示云端生成，不代表真实云端训练、计费或推理已经发生。对外使用视频时，请按团队既有的证据口径标注（例如注明"功能演示"），不要把演示画面当作实测数据引用。

## 2. 构建与安装

```powershell
cd D:\GitHub\WAVE\repos\WAVE-app
.\hvigorw.bat assembleHap --mode module -p product=default -p module=entry@default -p buildMode=demo --no-daemon
```

安装到已启动的模拟器（DevEco 里也可以在 Build Mode 下拉框选择 `demo` 后直接 Run）：

```powershell
$hdc = 'E:\DevEco Studio\sdk\default\openharmony\toolchains\hdc.exe'
& $hdc install -r .\entry\build\default\outputs\default\entry-default-signed.hap
& $hdc shell aa start -a EntryAbility -b com.wavecloud.mobile
```

注意：演示云端的数据保存在内存里，**每次冷启动 App 都会重置**（新上传的图片、新建的训练任务会清空）。正式录制前先彻底关闭再打开一次 App。

## 3. 核心展示流程（约 3 分 30 秒）

| 段落 | 时长 | 操作 | 画面要点 |
|---|---|---|---|
| ① 启动与登录 | 0:00–0:15 | 打开 App → 点「登录」（账号已预填） | 品牌启动页、渐变登录页 |
| ② 云端协同总览 | 0:15–0:30 | 首页停留 3 秒，向上滑 | 云端在线、项目/图片/任务统计、正在训练的「输电线路巡检」、最近动态 |
| ③ 现场采集 | 0:30–1:05 | 「现场采集」→「从相册选择」（已全选 8 张）→「添加 8 张」→「上传 8 张」 | 逐张上传打勾（约 5 秒）→「云端 AI 自动标注中」（约 4 秒）→ 8 张图片、8 个目标，小目标框叠加在缩略图上 |
| ④ 一键云端训练 | 1:05–1:35 | 「用新数据训练模型」→ 连续点「下一步」→「提交到云端训练」→「确认提交」 | 数据集已变为 1,292 张；YOLO26-S 推荐；Ascend 910B，费用预估 ¥4.99；6 段执行流水线 |
| ⑤ 训练实时监控 | 1:35–2:40 | 停留在任务详情，中途向下滑 | 排队 → 分配 Ascend 910B → 同步数据 → 逐轮训练（进度环、六项指标、mAP/Loss 曲线实时增长）→ 评估 → 导出 ONNX → 发布；绿色「模型已发布为云端推理服务」卡片 |
| ⑥ 实时识别 | 2:40–3:20 | 「立即实时识别」→ 滑到底点「开始识别」→ 上滑回取景器，依次点视频源「训练场」「园区远景」「电力走廊」 | 新模型自动选中（标「最新」）；LIVE、5 FPS、云端耗时约 30 ms；双目标、远距小目标检测 |
| ⑦ 收尾 | 3:20–3:35 | 返回首页 →「我的」 | 最近动态出现「推理服务已发布」；账单出现本次训练消费 |

可选补镜：「项目」页的资源概览与数据集版本划分；「任务」页筛选；任务详情里的暂停/继续。

## 4. 节奏调整

训练耗时由 `DemoCloud.ets` 顶部常量和 `trainMs()` 控制：排队 2.5 s、分配 2.2 s、同步 2 s、评估 2.6 s、导出 3 s；训练段为 `轮次 × 550 ms`，限定在 24–60 秒之间。录制时在向导里选「50 轮」可把训练段缩短到约 28 秒。

实时识别默认 5 FPS；取景器会缓慢推近，模拟手持拍摄。识别框最小显示 22 vp，远距小目标也能看清。

## 5. 相关文件

- `entry/src/main/ets/theme/WaveTheme.ets`：设计系统（Logo 取色、字号、圆角、状态色）
- `entry/src/main/ets/components/WaveWidgets.ets`：状态标签、进度条组件
- `entry/src/main/ets/demo/DemoCloud.ets`、`DemoMedia.ets`：演示云端与素材索引
- `entry/src/main/ets/services/ApiClient.ets`：`DEMO_BUILD` 时转交演示云端
