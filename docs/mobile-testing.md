# HarmonyOS AppGallery 发布准备测试记录

## Competition release 验证（2026-08-24）

当前源码已完成一次新的正式 release 构建，不再以 2026-08-03 的 unsigned 模拟器包作为最新构建证据。

- Bundle Name：`com.wavecloud.mobile`。
- 版本：`1.0.0 (1000000)`。
- Release API：`https://wave-acvp-cloud.site/api/v1`，release 不允许自定义地址、Mock grant UI 或内部诊断。
- `check-release-readiness.ps1`：`PASS`。
- Huawei CodeLinter：工程与当前 ArkTS 文件均 `defects=[]`。
- Hvigor unit tests：通过。
- `assembleApp` release 构建：通过。
- 当前 signed APP：`build/outputs/default/WAVE-app-default-signed.app`，797,236 bytes。
- SHA-256：`212DC38D868F92B1610EA36526EA7CFA7BBB42FFC6EE918B7C549ABB7846CF4B`。
- HarmonyOS `hap-sign-tool` 密码学验证：`SIGNATURE_VERIFIED=True`。
- tracked `build-profile.json5` 不含签名材料；release 构建只在执行期间注入被 Git 忽略的本地 signing config，并在 `finally` 中恢复 tracked profile。
- 公网首页、隐私政策、用户协议、数据删除指南均经 HTTPS 返回 HTTP 200。

仍未完成的关键证据是**真实 HarmonyOS Phone**。当前 signed APP 已可作为真机候选包，但包签名、模拟器历史结果或编译通过都不能替代真机 Camera、登录、生产推理和前后台生命周期录像。生产 WAVE-cloud 的数据库依赖路径也必须在正式演示前恢复稳定。

---

## 个人发布主体跟进验证（2026-08-03，历史快照）

- 验证提交：`c65d9bb`
- 合并后基线：`origin/master@9f864c3`
- Bundle Name：`com.wavecloud.mobile`
- 版本：`1.0.0 (1000000)`
- 新 unsigned debug HAP：829,179 bytes
- SHA-256：`03E1749781E9CE007DCE1E1D29544F461164835A1DE6AF050AC389ADFEEDA383`
- 设备：HarmonyOS 6.1.0.126(SP1DEVC00E120R4P11) Phone 模拟器，x86_64

本次使用 `hdc install -r` 在不清空应用数据的情况下覆盖安装最终代码。冷启动停留在 `2026-08-03-v3` 隐私同意页，旧登录会话没有在同意前恢复；页面可分别打开隐私政策和用户协议，政策页显示个人信息处理者 `mratgnothing`、联系电话与南京联系/注册地址，且不存在待填写占位符。此时 `CAMERA` 权限状态保持 `-1`，证明首次页未触发相机授权。

点击“同意并继续”后，应用才恢复既有登录会话并进入移动控制台；再次强制停止并冷启动后，v3 同意状态和既有会话均正常恢复。项目页成功加载当前工作区和 1 个根级项目，未出现加载错误。进入摄像头页时，页面先展示上传用途说明，`CAMERA` 仍为 `-1`；只有点击“了解并请求摄像头权限”后系统才弹出授权框。选择“不允许”后，页面提示“摄像头权限被拒绝；控制台其他功能仍可使用”，并提供系统设置后的重试入口，权限状态仍为 `-1`，应用未崩溃。

进程日志仅记录 `EntryAbility created` 和 `WAVE page loaded` 两条应用自有生命周期日志，未出现 token、密码、图片或完整业务响应。Home/重新打开完成后台与前台切换，无应用崩溃；系统日志中的并发 QoS `errno=4` 来自模拟器系统组件，不作为应用功能失败。

CodeLinter 对 26 个 ArkTS 文件和工程汇总均为 `defects=[]`；Hypium/ArkTS type check 和 debug HAP 构建通过。严格 release 门禁按预期阻断，唯一代码外构建输入为真实 `WAVE_RELEASE_API_BASE_URL` 与用户私有签名材料。

三份法律 HTML 使用真实 Chromium 390×844 视口渲染。首次检查发现默认盒模型导致窄屏溢出，改为 `border-box` 后三页均为 `clientWidth=390`、`scrollWidth=390`、`bodyWidth=390`，无横向溢出。

本次没有执行允许摄像头、真实图像推理或真实 Phone 矩阵，也没有把模拟器 unsigned debug 结果写成市场发布证据。剩余验收仍需可达的正式 HTTPS 后端、审核账号、用户私有合法签名材料、正式隐私/协议 URL，以及真实 Phone。

---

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
| unsigned debug HAP | 构建通过 | 829,179 bytes；唯一 Hvigor 警告为没有 signingConfig |

最终未签名 HAP：

```text
entry\build\default\outputs\default\entry-default-unsigned.hap
SHA-256 03E1749781E9CE007DCE1E1D29544F461164835A1DE6AF050AC389ADFEEDA383
```

## 人工/真机验收清单

以下项目需要合法签名、真实 HarmonyOS Phone、正式可达后端、审核账号与用户自有 ONNX 模型。本次环境不满足，因此不写成已通过：

- signed HAP 安装、启动、四 Tab 小屏布局、深色模式、安全区与前后台崩溃检查；
- 真实 Phone 上首次允许、拒绝、永久拒绝后到系统设置重新允许 CAMERA；
- 后置相机被其他应用占用、系统中断、Surface 重建、横竖屏和页面切换；
- Phone 到 WAVE-cloud 的局域网/HTTPS、401、超时、取消、离线摘要和重试；
- PhotoViewPicker 选择/取消、20 MB 限制、JPEG 转换、可写数据集上传和带签名预览 URL；
- 用户自有真实 ONNX 模型对 Camera JPEG 给出模型相关预测，且 bbox 与 Preview Surface 几何一致；
- 不同 Phone 的 5/2/1/0.5 FPS、长边 640 JPEG、单在途背压、RTT 拥堵降速与内存/发热；
- release 签名、HTTPS 证书链和发布包验收。

## 证据解释

Hvigor 成功证明当前 ArkTS、资源、权限和工程配置能由本机 API 24 工具链打包。Hypium 证明坐标、URL、政策版本、会话清理和脱敏纯逻辑在本机执行通过。CodeLinter 提供当前静态规则零缺陷结果。pytest 证明服务端权限、参数、幂等、迁移与兼容响应通过回归。

这些证据不证明 signed 安装、Phone Camera Kit 生命周期、真实手机网络、真实云训练、真实 Provider 计费或特定模型精度。queued Job、quote、preview、readiness、simulation 和 Mock 账变都不是真实执行闭环证据。
