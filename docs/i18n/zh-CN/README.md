# WAVE App

[English](../../../README.md) · **简体中文** · [繁體中文](../zh-TW/README.md) · [日本語](../ja/README.md) · [Français](../fr/README.md) · [Español](../es/README.md)

WAVE 的独立 HarmonyOS 原生 Phone 客户端。工程使用 ArkTS、ArkUI、Stage/UIAbility、Navigation、Camera Kit、Asset Store Kit、Network Kit、Image Kit、OHPM 与 Hvigor Wrapper，不含 Android 实现。后端由独立的 [WAVE-cloud](https://github.com/Ascend-Computing-Visual-Platform/WAVE-cloud) 仓库提供。

## 已实现

| 功能 | 实现边界 |
|---|---|
| 登录与恢复 | 真实调用 `/api/v1/auth/login`、`/auth/me`；access token 只存 Asset Store，密码不落盘 |
| 四 Tab 控制台 | 首页、项目、任务、我的；支持工作区切换、活动、离线摘要与重同步 |
| 项目与任务 | 真实读取根级项目、数据集、版本、模型、Job；详情含指标/loss/日志/结果/artifact/checkpoint |
| 数据集图片采集 | 选择本地图片、压缩为最长边 ≤1920 的 JPEG、二次确认后上传到用户可写数据集，并按当前 `preview_url` 契约浏览最近图片 |
| 训练六步向导 | 使用服务端真实模板/组合与 checkpoint 白名单，执行 validate/quote/preview，确认后幂等创建 queued Job |
| Job 控制 | pause/resume/retry/cancel 为固定 schema 控制面迁移；cloud stop 有二次确认并以后续 Provider 回写为准 |
| Mock 账本 | 整数分、幂等键、唯一 ledger id、默认关闭；不是支付或 Provider 充值 |
| 摄像头云推理 | 用户选项目/项目内 ONNX；后置预览；长边 ≤640 JPEG；5/2/1/0.5 FPS、单在途背压/拥堵降速；真实 owner-scoped ONNX Runtime；检测框叠加 |
| 安全网络层 | 集中 Bearer/envelope/status/error/timeout/cancel；401 清会话；非 DEBUG 只允许 HTTPS |
| 隐私与删除 | 首次启动先展示本地隐私政策/用户协议；同意前不读取 Token、不联网、不申请相机；支持撤回同意并清理本地凭据/摘要，以及提交可审计的账号与数据删除申请 |

“开始测试”目前禁用，因为 WAVE 后端尚无可审计的 test-job 创建/执行契约。queued 训练 Job 只表示已排队，真实执行仍需 Training Agent/Provider 层。

## 界面与演示构建

界面统一使用 `entry/src/main/ets/theme/WaveTheme.ets` 的设计系统（主色取自 WAVE Logo 紫色渐变）。录制功能展示视频时使用 `-p buildMode=demo` 构建：网络请求由内置演示云端应答，界面与正式构建一致；正式与调试构建不启用。详见 [演示构建与录制脚本](docs/demo-recording.md)。

## 快速构建

前提：DevEco Studio 6.1 和 HarmonyOS API 24 SDK。若 DevEco 不在 `E:\DevEco Studio`，先设置 `DEVECO_STUDIO_HOME`。

```powershell
cd D:\GitHub\WAVE\repos\WAVE-app
& 'E:\DevEco Studio\tools\ohpm\bin\ohpm.bat' install --all
.\hvigorw.bat test --mode module -p module=entry@default -p product=default --no-daemon
.\hvigorw.bat assembleHap --mode module -p product=default `
  -p module=entry@default -p buildMode=debug --no-daemon
```

在 Pura 90 模拟器上构建、安装并启动（等价于 DevEco 里点 Run）：

```powershell
.\scripts\run-on-emulator.ps1
```

`unsigned debug HAP：entry\build\default\outputs\default\entry-default-unsigned.hap`；配好签名后同名目录下还有 `entry-default-signed.hap`。

debug Phone 联调时，登录页 API 地址必须是手机可达的 WAVE-cloud 地址并包含 `/api/v1`。回环地址只在后端与客户端位于同一设备时有效。release 构建隐藏自定义地址、Mock 写入和内部诊断，默认连接 `https://wave-acvp-cloud.site/api/v1`；如需覆盖，设置 `WAVE_RELEASE_API_BASE_URL`。`entry/hvigorfile.ts` 在构建阶段校验并注入地址，IDE 和命令行共用；不要把 `@param:` 占位符直接写入 `buildProfileFields`。

## AppGallery 发布准备

仓库不保存 Release 证书、Profile、密码、审核账号或 AGC 凭据。代码侧检查可直接运行：

```powershell
./scripts/release/check-repository-static.ps1
./scripts/release/run-code-linter.ps1
```

配置发布主体确认的正式 HTTPS 后端与本地 DevEco Signing Config 后，使用 `scripts/release/build-release.ps1 -AssembleApp` 构建并校验 signed APP。未完成签名、真机、公网后端、法务/资质和 AGC 人工步骤前，不得称为可提交审核。

## 文档

- [API 审计](docs/mobile-api-audit.md)
- [架构](docs/mobile-architecture.md)
- [开发指南](docs/mobile-development.md)
- [演示构建与录制脚本](docs/demo-recording.md)
- [测试证据](docs/mobile-testing.md)
- [已知限制](docs/mobile-known-limitations.md)
- [发布执行指南](../../release/appgallery-release-guide.md)
- [严格人工顺序](../../release/manual-actions.md)
- [发布阻塞项](../../release/release-blockers.md)
- [隐私政策草案](../../legal/privacy-policy-zh-CN.md)
- [用户协议草案](../../legal/user-agreement-zh-CN.md)
- [删除指南草案](../../legal/data-deletion-guide-zh-CN.md)

## 迁移说明

主应用由 WAVE-cloud monorepo 的 `mobile/harmony` 迁入本仓库；原 WAVE Camera 原型的提交历史和 `prototype/web-preview` 网页预览继续保留。数据集图片浏览/上传场景已按正式客户端的 Asset Store 会话、集中网络层和 HTTPS 边界重新实现。

当前 HAP 未签名，没有 Phone/模拟器验收证据。构建通过不代表 Camera Surface、权限、签名安装、真实手机网络或真实云训练已验证。
