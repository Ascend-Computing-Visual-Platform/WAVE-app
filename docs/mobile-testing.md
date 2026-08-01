# HarmonyOS Phone MVP 测试记录

> 验证日期：2026-08-01
> 分支：`codex/migrate-harmony-console`
> 独立仓库起点：`93005d8d90b0f4d039ebcf4fee52fad2c12c1ed7`

## 自动化命令

```powershell
# HarmonyOS 纯函数单测
cd D:\GitHub\WAVE-app
.\hvigorw.bat test --mode module -p module=entry@default -p product=default --no-daemon

# unsigned debug HAP
.\hvigorw.bat assembleHap --mode module -p product=default `
  -p module=entry@default -p buildMode=debug --no-daemon

# 后端全量回归
cd D:\GitHub\WAVE-cloud
.\.venv\Scripts\python.exe -m pytest backend/tests -q -p no:cacheprovider

# 语法与补丁检查
.\.venv\Scripts\python.exe -m compileall -q backend/app backend/tests
git diff --check
```

## 已验证结果

| 范围 | 结果 | 证据/覆盖 |
|---|---|---|
| ArkTS 严格编译 | 通过 | HarmonyOS 6.1.1 API 24；Camera/Network/Asset Store/Image Kit 路径均进入编译 |
| release 模式编译 | 通过 | `buildMode=release` 成功；证明 `BuildProfile.DEBUG`/HTTPS 分支可编译，未代替真机 HTTPS 验收 |
| OverlayMapper Hypium | 6/6 通过 | equal aspect、center-cover crop/clamp、无 bbox、contain letterbox、水平镜像、顺时针 90° |
| DatasetCollectionService Hypium | 3/3 通过 | 当前后端相对 `preview_url`、无前导斜杠和绝对 OBS URL |
| OverlayMapper coverage | lines 92.86%，functions 100%，branches 77.78% | `entry/.test/default/outputs/test/reports/inference/index.html`；测试产物不入 Git |
| 后端全量 pytest | 551 passed，2 skipped | 退出码 0；545 个已有依赖 deprecation warnings；209.94 秒 |
| Black 后风险面专项 pytest | 55 passed | compute/deploy/jobs/task-specs；退出码 0；35.42 秒 |
| 新增后端风险面 | 已被全量回归覆盖 | owner/auth、Job 固定迁移与 cancel、日志 tail、Pipeline 幂等、整数分 Mock 账本、推理 MIME/空文件/大小/模型 owner |
| unsigned debug HAP | 构建通过 | 769,941 bytes；唯一警告为没有 signingConfig |

最终未签名 HAP：

```text
D:\GitHub\WAVE-app\entry\build\default\outputs\default\entry-default-unsigned.hap
SHA-256 0C18F91F413F50B4A5A564472C18ED85D255142B8638E6964A93524355B64C94
```

## 人工/真机验收清单

以下项目需要合法签名、HarmonyOS Phone/模拟器、可达后端、账号与用户自有 ONNX 模型。本次环境不满足，因此不写成已通过：

- signed HAP 安装、启动、四 Tab 小屏布局、深色模式、安全区与前后台崩溃检查；
- 首次允许、拒绝、永久拒绝后到系统设置重新允许 CAMERA；
- 后置相机被其他应用占用、系统中断、Surface 重建、横竖屏和页面切换；
- Phone 到 WAVE-cloud 的局域网/HTTPS、401、超时、取消、离线摘要和重试；
- PhotoViewPicker 选择/取消、20 MB 限制、JPEG 转换、可写数据集上传和带签名预览 URL；
- 用户自有真实 ONNX 模型对 Camera JPEG 给出模型相关预测，且 bbox 与 Preview Surface 几何一致；
- 不同 Phone 的 5/2/1/0.5 FPS、长边 640 JPEG、单在途背压、RTT 拥堵降速与内存/发热；
- release 签名、HTTPS 证书链和发布包验收。

## 证据解释

Hvigor 成功证明当前 ArkTS、资源、权限和工程配置能由本机 API 24 工具链打包。Hypium 证明坐标纯函数在本机执行通过。pytest 证明服务端的权限、参数、幂等与兼容响应通过回归。

这些证据不证明 signed 安装、Phone Camera Kit 生命周期、真实手机网络、真实云训练、真实 Provider 计费或特定模型精度。queued Job、quote、preview、readiness、simulation 和 Mock 账变都不是真实执行闭环证据。
