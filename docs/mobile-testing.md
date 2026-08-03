# HarmonyOS AppGallery 发布准备测试记录

> 验证日期：2026-08-03
>
> 分支：`release/appgallery-readiness`
>
> WAVE-app 基线：`origin/master`@`da822f9`；WAVE-cloud 基线：`origin/dev`@`c1db36a`

## 自动化命令

```powershell
# HarmonyOS 纯函数单测
cd D:\GitHub\WAVE-app
./scripts/release/check-repository-static.ps1
./scripts/release/run-code-linter.ps1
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
| release 模式编译 | `BLOCKED` | 未提供真实 `WAVE_RELEASE_API_BASE_URL`；Wrapper 负向测试确认会立即失败，未用示例域名伪造通过 |
| Hypium | 12/12 通过 | OverlayMapper 6、DatasetCollectionService 3、隐私政策版本 1、内存会话清理 1、敏感错误脱敏 1 |
| Huawei CodeLinter | 通过 | 26 个 `entry/src/main/ets` 文件及 project 汇总均为 `defects=[]` |
| 静态发布门禁 | `CODE_ONLY_PASS` | JSON/JSON5 38、Markdown 23；明确警告真实生产 URL 与签名未配置 |
| OverlayMapper coverage | lines 92.86%，functions 100%，branches 77.78% | `entry/.test/default/outputs/test/reports/inference/index.html`；测试产物不入 Git |
| 后端全量 pytest | 596 passed，2 skipped | 退出码 0；558 个已有依赖 deprecation warnings；314.10 秒 |
| 删除申请专项 pytest | 3/3 通过 | auth、固定确认、创建/查询/复用/撤销、即时删除默认关闭 |
| Alembic 迁移专项 | 1 passed，2 skipped | SQLite 升级/表存在/降级通过；PostgreSQL/MySQL URL 未配置所以跳过 |
| unsigned debug HAP | 构建通过 | 826,306 bytes；唯一 Hvigor 警告为没有 signingConfig |

最终未签名 HAP：

```text
entry\build\default\outputs\default\entry-default-unsigned.hap
SHA-256 5C6AF76460028B90B8A980BF99A424530A119EE2103DEDE5E5A00BF3BA92E848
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

Hvigor 成功证明当前 ArkTS、资源、权限和工程配置能由本机 API 24 工具链打包。Hypium 证明坐标、URL、政策版本、会话清理和脱敏纯逻辑在本机执行通过。CodeLinter 提供当前静态规则零缺陷结果。pytest 证明服务端权限、参数、幂等、迁移与兼容响应通过回归。

这些证据不证明 signed 安装、Phone Camera Kit 生命周期、真实手机网络、真实云训练、真实 Provider 计费或特定模型精度。queued Job、quote、preview、readiness、simulation 和 Mock 账变都不是真实执行闭环证据。
