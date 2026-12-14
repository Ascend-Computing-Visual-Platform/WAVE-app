# HarmonyOS Phone MVP 开发指南

[English](../../../mobile-development.md) · **简体中文** · [繁體中文](../../zh-TW/docs/mobile-development.md) · [日本語](../../ja/docs/mobile-development.md) · [Français](../../fr/docs/mobile-development.md) · [Español](../../es/docs/mobile-development.md)

## 环境基线

| 工具 | 本次已审计版本/路径 |
|---|---|
| DevEco Studio | `243.24978.46.36.611300`，`E:\DevEco Studio` |
| HarmonyOS SDK | `6.1.1.125`，API 24 |
| OHPM | `6.1.2.285` |
| Hvigor / plugin | `6.24.4` |
| Node / JBR | DevEco Studio 内置，JBR 21 |

工程使用 ArkTS、ArkUI、Stage/UIAbility、Navigation、Camera Kit、Asset Store Kit、Network Kit、Image Kit、OHPM 与 Hvigor Wrapper。目标 SDK `6.1.1(24)`，兼容 SDK `6.0.0(20)`，设备类型只有 `phone`，包名 `com.wavecloud.mobile`。工程骨架与配置以本机 DevEco Empty Ability 模板和 API 24 d.ts 为准。

## 打开与构建

DevEco Studio 选择 **Open**，打开：

```text
D:\GitHub\WAVE\repos\WAVE-app
```

> 不要用 `D:\GitHub\WAVE-app` 打开。那是 NTFS junction，hvigor 6.x 会校验
> `fs.realpathSync.native(模块目录) === 模块目录`，junction 被解析成真实路径后会被判成
> `00303149 Configuration Error / Path not found`，模块识别不出来，Run 配置也就为空。

首次打开等待 OHPM/Hvigor 同步。命令行可重现同一过程：

```powershell
cd D:\GitHub\WAVE\repos\WAVE-app
& 'E:\DevEco Studio\tools\ohpm\bin\ohpm.bat' install --all
.\hvigorw.bat test --mode module -p module=entry@default -p product=default --no-daemon
.\hvigorw.bat assembleHap --mode module -p product=default `
  -p module=entry@default -p buildMode=debug --no-daemon
```

`hvigorw.bat` 优先读取 `DEVECO_STUDIO_HOME`，未设置时在本机回退到 `E:\DevEco Studio`，使用 IDE 内置 Node、JBR、SDK 和 Hvigor，不自动下载 SDK。

构建输出：

```text
mobile\harmony\entry\build\default\outputs\default\entry-default-unsigned.hap
```

## 签名与设备

仓库故意不提交 signingConfig。本机调试时把 `local-signing.json5`（已被 Git 忽略）的内容并入 `build-profile.json5`，`products[].signingConfig` 指向 `default`；签名材料在 `D:\Doc\真·学习资料\揭榜挂帅`（`wavecloud_release.p12`、`WAVE Release Profile 2026Release.p7b`、`WAVE Release 2026.cer`）。这套 release 签名已验证可以装进 Pura 90 模拟器（HarmonyOS 6.1.1 API 24）。提交前用 `git checkout -- build-profile.json5` 还原。证书私钥、密码、profile 与个人签名文件不得提交到 Git。

也可以改用 DevEco **Project Structure / Signing Configs** 自动生成调试签名。设备侧用 `.\scripts\run-on-emulator.ps1` 一键完成构建、安装与启动。

首次真机验收按 `docs/mobile-testing.md` 人工清单执行，特别检查 CAMERA 拒绝/重试、Surface 重建、前后台释放、离线摘要与取消请求。

## 演示构建

`-p buildMode=demo` 生成演示包（`DEMO_MODE=true`），用于录制功能视频，不连接后端。构建、安装和录制流程见 [演示构建与录制脚本](demo-recording.md)。根目录 `build-profile.json5` 的 `buildModeSet` 需要保留 `demo` 一项；还原本地签名配置时注意不要把它一起删掉。

## 后端联调

客户端只访问 WAVE-cloud `/api/v1`。debug 默认值位于 `entry/build-profile.json5`，debug 登录页可切换服务地址。Phone 上的 `127.0.0.1` 指向手机本身，联调时必须填手机可达的局域网地址或 HTTPS 域名，且保留 `/api/v1`。release 登录页不允许改址，默认使用 `https://wave-acvp-cloud.site/api/v1`；`entry/hvigorfile.ts` 统一处理覆盖值，优先级是 Hvigor 参数 `waveReleaseApiBaseUrl`、环境变量 `WAVE_RELEASE_API_BASE_URL`、release 配置默认值。覆盖值必须使用 HTTPS；非法地址在编译前失败。

- debug 构建允许局域网 HTTP，用于本地调试。
- release 构建默认使用 `https://wave-acvp-cloud.site/api/v1`；脚本会拒绝示例、内网、非 HTTPS 或不以 `/api/v1` 结尾的地址。运行时 `ApiClient.requireAllowedTransport()` 再拒绝非 HTTPS 和自定义改址。
- 请确保手机与后端可互访，防火墙/网关允许 API 端口，HTTPS 证书链可信。

推理前，当前账号必须已在 WAVE 中上传可执行 `.onnx` 文件并关联所选项目。客户端只列出该项目中当前用户可读的 ONNX 模型，不携带固定样例模型，失败时不生成假预测。

## Mock 账本配置

模拟充值默认不可用。仅在本地开发/演示环境显式开启：

```text
COMPUTE_MOCK_GRANT_ENABLED=true
```

生产环境保持 `false`。新 `/compute/account/mock-grant` 使用整数分、owner-scoped 幂等键和 BillingLedger；旧 `/compute/account/dev-grant` 也受同一开关保护。两者都不连接支付或 Provider 钱包。

## 安全与代码约定

- API 数据先定义显式 interface，源码不引入 `any`/`unknown`。
- 页面不直接构造 HTTP 请求、Bearer header 或具体服务 URL；envelope/status/error/timeout/cancel 集中在 `ApiClient`。
- 密码只用于当前登录请求，成功后清空；access token 只进 Asset Store/内存。
- Preferences 只保存脱敏摘要；不保存 Token、密码、原始帧、完整日志或超参数。
- Camera 新路径必须在失败、系统中断、页面隐藏与销毁时停止 timer/request，释放 PixelMap/ImageSource/Packer/session/output/input。
- Job 文案区分控制面状态、Training Agent 真实执行和 Provider 远端操作。Mock price、quote、preview、readiness 不写成资源已创建。
- 每次改动至少运行相关 pytest、Hypium 与 `assembleHap`；发布前运行后端全量回归。
