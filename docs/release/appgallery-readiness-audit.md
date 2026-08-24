# WAVE AppGallery 发布准备审计（历史快照）

> 本文是 2026-08-03 的历史审计，不再代表当前发布状态。2026-08-24 起请以 [release-blockers.md](release-blockers.md)、当前 release scripts、当前 signed APP 和真实设备/后端验收为准。

审计基线：WAVE-app `origin/master`@`da822f9`；WAVE-cloud `origin/dev`@`c1db36a`；发布分支均为 `release/appgallery-readiness`。审计日期：2026-08-03。

## 结论

代码侧已建立发布构建、隐私、签名隔离、静态门禁和删除申请整改，个人发布主体mratgnothing已写入法律文本与 App 内文案。HarmonyOS 6.1 模拟器已安装运行 unsigned debug 包并验证新版隐私门禁。当前仍不能提交 AppGallery 审核：生产 API 尚无经验证的公网 HTTPS 地址，用户未配置合法 Release 证书/Profile，未生成并安装 signed APP，未完成真实 HarmonyOS Phone 验收与市场截图，且当前暂无软件著作权/版权资质和 APP 备案。

## 工程配置

| 项目 | 实际结果 | 结论 |
|---|---|---|
| Bundle Name | `com.wavecloud.mobile` | 固定，不得变更 |
| 版本 | `versionCode=1000000`、`versionName=1.0.0` | 正整数且为首次候选；需确认 AGC 未存在更高 versionCode |
| SDK | target `6.1.1(24)`、compatible `6.0.0(20)`、HarmonyOS | API 24 目标合理；兼容范围需设备矩阵验证 |
| 设备 | `deviceTypes=[phone]` | 只发布 Phone |
| Ability | 仅 `EntryAbility`，主页入口要求 `exported=true` | 无无用 Ability/ExtensionAbility/备份组件 |
| 权限 | INTERNET、GET_NETWORK_INFO、CAMERA | 与实际能力一致；无位置/麦克风/通讯录/通知/广泛媒体权限 |
| 页面 | `pages/Index`；Navigation 目的地为代码内组件 | 无测试页或开发菜单进入 entry 配置 |
| 图标与名称 | 原创 W 图形 SVG、名称 WAVE、明暗启动背景 | 非系统占位图；正式品牌使用权和导出效果需主体确认 |
| debug/release | release 启用混淆并覆盖 BuildProfile 字段 | release 固定参数化 HTTPS API，关闭地址切换、Mock 写入口和内部诊断 |
| 签名 | 仓库 `signingConfigs=[]` | 符合不提交秘密要求；正式签名是 USER_REQUIRED |

`prototype/web-preview` 位于 entry 模块之外，不打入 HAP，但属于开发原型，市场截图和文案不得引用其 Mock 页面。

## API、安全、日志与缓存

- API 请求集中在 `ApiClient`，设置连接/读取超时、禁用缓存、支持取消；401 触发 Token 清理并回到登录。
- access token 仅进入 Asset Store 和进程内存；密码只进入一次 form 请求，登录成功后清空，不写 Preferences。
- release 的 `API_BASE_URL` 必须由 `waveReleaseApiBaseUrl` 参数提供；Wrapper 和发布脚本在缺失时失败，不回退到 HTTP/localhost。
- release 的 `setApiBase` 拒绝不同于编译地址的值，登录页不显示服务器地址输入。
- 服务端 `error/detail` 在展示前通过 `SensitiveDataRedactor` 移除 Bearer、token、password、secret 和 apiKey 值。
- 客户端日志仅含 Ability 生命周期与页面加载错误，不记录 Token、密码、帧字节、完整响应或业务数据；release 应在真机日志复核。
- SummaryCache 仅保存有界脱敏用户/项目/Job 摘要。退出、撤回同意时清除；Token 由退出、撤回和 401 清除。
- 摄像头帧在内存压缩，不落盘；停止、离页、Surface 销毁或后台时停止 timer、取消请求并释放 Camera Session/Output/Input。
- 图片 Picker 返回内容在内存转换后上传。临时 PixelMap/ImageSource/Packer 的释放需真机内存与生命周期验收。
- 无 WebView 和任意 scheme 外跳。当前 app 不声明自定义 URL scheme。

## 搜索审计摘要

对 app 源码、配置、脚本和文档检查了 HTTP/localhost/loopback、Authorization/Bearer、token/password/secret/apiKey、console/hilog、Mock、TODO/FIXME、调试开关、签名扩展和个人绝对路径。允许项只有 debug BuildProfile 的 localhost HTTP、协议校验字符串、标准 Authorization 组装、说明性占位符和开发原型。发布门禁禁止这些值进入 release 地址、凭据或 tracked 签名材料。

WAVE-cloud 仍包含 simulation/provider preview/Mock 等控制面路径，详见 `production-backend-readiness.md`；不得依据接口存在宣称真实云执行完成。

## 隐私与权限流程

- 首次启动只读取本地政策版本和同意时间；未同意前不读 Token、不恢复登录、不查询网络、不同步数据、不申请 CAMERA、不上传。
- 用户可本地查看政策与协议；同意后才恢复会话。政策版本变化会重新征得同意。
- “我的”提供政策、协议、撤回同意、删除申请、状态查询与退出清理入口。
- CAMERA 只在摄像头页面展示上传用途后由用户主动触发；拒绝不影响控制台。永久拒绝有系统设置文字引导，但真实跳转设置和不同拒绝状态仍需 Phone 验收。
- 系统 Photo Picker 避免广泛媒体权限。

## 产品真实性分类

| 分类 | 能力 | 证据与口径 |
|---|---|---|
| 已真实实现且有自动证据 | API 客户端、Asset Store Token 代码、项目/任务读取、控制面接口、坐标映射、数据集图片服务、发布门禁、删除申请接口 | ArkTS 编译/Hvigor、Hypium、pytest 和静态门禁；不等于设备或生产验收 |
| 已实现但无设备验收 | 登录/恢复、Photo Picker、Camera Kit 生命周期、Surface 预览、权限拒绝、摄像头抽帧、深色模式和安全区 | 必须 Phone/模拟器实测 |
| 仅控制面 | validate、quote、Pipeline preview、queued Job 创建、pause/resume/retry/cancel、Provider stop 请求 | 不代表执行器已领取、资源已创建或训练已执行 |
| Mock | 平台余额、mock grant、mock ledger、mock price；`prototype/web-preview` | release 隐藏 Mock 写入口；余额持续标注非支付 |
| 数据结构/接口契约 | 部分 Provider readiness、未完整渲染的分类/分割/跟踪结果、test-job 规划 | 不宣传为完整能力 |
| 被执行层阻塞 | queued 训练、部分云 Provider、真实费用与 artifact 闭环 | 需 Training Agent/Provider 与真实账号证据 |
| 未实现/明确禁用 | 真实支付、端侧离线推理、完整 test-job 创建执行、所有任务类型可视化 | 不进入截图与市场文案 |

## 界面与资源质量

现有页面覆盖加载、空状态、缓存/离线、错误与重试；有深色颜色资源和系统安全区。核心发布问题已从界面移除：release 的服务器切换、Mock 写入口、内部诊断与 MVP 开发者措辞。字体放大、横向溢出、可访问性朗读、点击区域、不同安全区、相机 Surface 方向及恢复流程仍需设备验收。

AppScope 原创 SVG 为候选品牌资产，不含第三方商标元素；发布主体需确认 WAVE 名称/商标权和 AGC 要求的 PNG 导出、圆角/透明区/色域效果，确认前不称为最终品牌资产。

## 当前自动证据

- OHPM install：通过。
- API 24 debug unsigned HAP：构建通过；Hvigor 明确警告无 signingConfig。
- Hypium：`12 passed`；新增隐私版本、内存会话清理和错误脱敏覆盖。
- Huawei CodeLinter：26 个 ArkTS 源文件与项目汇总零缺陷。
- WAVE-cloud：删除申请 `3 passed`；迁移 SQLite `1 passed`、服务器数据库 `2 skipped`；全量 `596 passed, 2 skipped`。
- 静态发布检查：`CODE_ONLY_PASS`，JSON/JSON5 38、Markdown 23；明确警告生产 URL 与签名未配置。
- unsigned debug HAP：826,306 bytes，SHA-256 `5C6AF76460028B90B8A980BF99A424530A119EE2103DEDE5E5A00BF3BA92E848`，签名条目 0。
- signed release、Phone 安装、设备矩阵、公网后端、真实截图和 AGC 审核：未完成。
