# HarmonyOS 移动端 MVP 架构

[English](../../../mobile-architecture.md) · **简体中文** · [繁體中文](../../zh-TW/docs/mobile-architecture.md) · [日本語](../../ja/docs/mobile-architecture.md) · [Français](../../fr/docs/mobile-architecture.md) · [Español](../../es/docs/mobile-architecture.md)

> 目标平台：HarmonyOS Phone
> 工具链：DevEco Studio 6.1、HarmonyOS 6.1.1 / API 24、OHPM 6.1.2.285、Hvigor 6.24.4
> 工程：独立仓库 `Ascend-Computing-Visual-Platform/WAVE-app`

## 产品范围

首版是 WAVE-cloud 的手机控制台与摄像头云推理客户端，包含：

- 真实 WAVE 账号登录、Asset Store access token 恢复与 401 回登录；
- 四个底部 Tab：首页、项目、任务、我的；
- 工作区、根级项目、数据集、项目版本、模型、活动、Job 与 Mock 账户摘要；
- 系统图片选择、JPEG 限尺转换、用户可写数据集上传与最近图片浏览；
- Job 筛选和详情：进度、当前/历史指标、loss 折线、最近日志、时间、Provider/设备/费用边界、失败信息、结果、artifact 与 checkpoint；
- 六步小屏训练向导：服务端真实模板限制、validate、quote、preview 与幂等 queued Job 创建；
- 默认关闭、整数分、幂等可审计的 Mock 充值；
- Camera Kit 后置预览、压缩 JPEG 抽帧、单在途背压、拥堵降速、owner-scoped ONNX Runtime 推理与检测框叠加；
- 有界离线摘要、写操作禁用、网络恢复重同步、深色资源与安全区。

项目文件夹递归、批量数据/模型上传、Workflow Canvas、标注、真实支付、视频流、端侧离线推理和完整分类/分割/跟踪视觉化不进入 MVP。单张数据集图片采集已进入 MVP。后端没有可审计 test-job 创建契约，因此“开始测试”明确禁用。

## 信息架构

```text
Navigation
├── 登录：开发服务地址、用户名/密码、会话恢复
└── 登录后 Tabs
    ├── 首页：工作区、状态概览、快捷训练/摄像头/图片采集、需关注 Job、活动
    ├── 项目：列表 → 项目详情 → 版本/数据/模型/Job/图片采集
    │                 ├── 六步训练向导
    │                 └── 摄像头云推理
    ├── 任务：项目/状态筛选 → Job 详情/控制/结果/日志
    └── 我的：账号、工作区、Mock 账本/SKU/quote/ledger、网络/隐私/构建、退出
```

`Navigation`/`NavPathStack` 管理详情和功能页，`Tabs` 固定承载四个主入口。

## 分层

```mermaid
flowchart TD
  UI["ArkUI Index / InferencePanel / DatasetCollectorPanel"]
  Domain["Auth / Console / JobCreation / Inference / DatasetCollection services"]
  HTTP["Typed ApiClient: bearer, envelope, timeout, cancel, HTTPS policy"]
  Cache["SummaryCache: sanitized Preferences summaries"]
  Vault["TokenVault: Asset Store"]
  Camera["CameraFrameController + FrameCompressor"]
  Mapper["OverlayMapper pure transform"]
  API["WAVE-cloud /api/v1"]

  UI --> Domain --> HTTP --> API
  UI --> Cache
  UI --> Vault
  UI --> Camera --> Domain
  Domain --> Mapper --> UI
```

- `config/`：集中开发 API 默认值，页面不硬编码具体服务 URL。
- `entryability/`：Stage 模型 `UIAbility`。
- `pages/`：根 Navigation、登录、四 Tab、项目/Job/训练向导目的地。
- `components/`：摄像头云推理与数据集图片采集垂直切片。
- `models/`：显式 ArkTS interface，源码无 `any`/`unknown`。
- `services/`：业务 API 组装；页面不创建 `HttpRequest`。
- `security/`：Asset Store access token 生命周期。
- `state/`：内存会话与脱敏摘要缓存。
- `camera/`：动态权限、后置 Preview/PhotoOutput、JPEG 限尺二次压缩和资源释放。
- `inference/`：detection bbox 的 crop/scale/rotation/mirror/contain/cover 纯函数。

工程不包含 Android、Kotlin、Java 或 Compose 实现。

## 网络、会话与离线

- 登录是 form-urlencoded，业务请求集中添加 Bearer，推理与数据集图片上传使用 Network Kit multipart JPEG。
- `ApiClient` 统一处理 HTTP 状态、`ok/error/detail` envelope、401/403、402、404、409、422、连接/读取超时和取消。
- 所有 Network Kit request 都设置 connect/read timeout；页面隐藏/销毁会 `cancelAll`。非 DEBUG 构建只允许 HTTPS。
- 服务端无 refresh token。真实 401 触发清除 Asset Store 和内存会话，回到登录；客户端不伪造 refresh。
- 密码登录后清空，access token 只存 Asset Store/内存。错误文本不包含 Token、密码、Provider 凭据或原始帧。
- 成功同步后，`SummaryCache` 写入脱敏的用户/工作区/项目/Job 摘要。后端不可达时显示缓存时间，禁用写操作，手动重试后恢复。
- Job 前台立即同步并每 5 秒单飞轮询；后台停止。未将普通 WebSocket 冒充 Socket.IO。

## 训练与计费边界

六步向导仅使用服务端返回的 task template/model/dataset format 组合，选择实际项目、数据集、项目版本和可支持模型；可选 checkpoint 也只显示后端校验白名单中的文件名。然后配置 epochs/batch/imgsz/optimizer/lr/workers，再选本地 GPU Agent、local Docker 或 ModelArts 契约。

`/task-specs/validate`、`/compute/quote`、`/pipelines/preview` 都是真实只读控制面调用。确认后使用 user-scoped 稳定 `Idempotency-Key` 调用 `/pipelines/jobs`，重放返回同一 Job，参数冲突返回 409。返回状态是 queued，不会在手机端自动创建 ComputeSession 或宣称训练已开始。

Mock 充值只接受有界整数分、验证当前用户、支持幂等重放/冲突、生成确定 ledger id，并由默认关闭的服务端开关保护。UI 固定显示：“当前为平台测试余额，不代表真实支付或可提现资产。”

## 摄像头云推理

```text
用户选项目/项目内 ONNX 模型
  → 用途说明与动态 CAMERA 授权
  → 后置 Preview + PhotoOutput JPEG
  → Image Kit 缩放（长边 ≤ 640）/重编码 quality 72
  → 5/2/1/0.5 FPS 调度，单在途上传，RTT 拥堵降速
  → JWT POST /api/v1/deploy/inference
  → owner-scoped ONNX Runtime CPU
  → request/model/task/image/prediction/latency 结构化结果
  → detection bbox 坐标映射与 ArkUI 叠加
```

客户端显示客户端 RTT、服务端总耗时、ONNX 耗时、有效 FPS、上传/跳过帧数、JPEG 字节和尺寸。上一请求未完成时跳过新帧。停止、页面隐藏、Surface 销毁或系统相机中断会停止调度、取消网络并释放 session/output/input。原始帧不落盘。

`OverlayMapper` 是不依赖 UI/Camera 的纯函数，处理 center crop、cover/contain、0/90/180/270 旋转、水平镜像与 clamp。当前后置相机使用 rotation 0/mirror false；真机传感器方向和 Surface 行为仍需验收。

## 权限与隐私

只声明 `ohos.permission.INTERNET`、`ohos.permission.GET_NETWORK_INFO` 和 `ohos.permission.CAMERA`。相机页先展示上传用途，由用户主动触发系统授权；拒绝时提供重试/系统设置指引，不阻断其他页面。

手机端不直接访问数据库、OBS AK/SK、Provider Token、在线服务 API key 或签名私钥。高风险远程停止仍由服务端权限、固定 schema 和客户端二次确认约束。
