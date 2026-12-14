# HarmonyOS Phone MVP 已知限制与真实性边界

[English](../../../mobile-known-limitations.md) · **简体中文** · [繁體中文](../../zh-TW/docs/mobile-known-limitations.md) · [日本語](../../ja/docs/mobile-known-limitations.md) · [Français](../../fr/docs/mobile-known-limitations.md) · [Español](../../es/docs/mobile-known-limitations.md)

> 状态日期：2026-08-03。本文区分已验证、已实现但未真机验收、Mock、仅契约和执行层阻塞。

## 交付状态

| 能力 | 状态 | 准确边界 |
|---|---|---|
| ArkTS/ArkUI Phone 工程 | 已构建并验证 | API 24 严格编译和 unsigned debug HAP 打包通过 |
| 登录、会话恢复、四 Tab 控制台 | 已实现，未真机验收 | 调用真实 WAVE API；本次无可用账号/签名/设备安装证据 |
| 项目、数据集、模型、版本、活动、Job 详情 | 已实现，未真机验收 | 读取服务端所属资源；项目列表仍为根级项目 |
| 单张数据集图片采集 | 已实现，未真机验收 | PhotoViewPicker 选择、JPEG 限尺转换、owner/协作权限写入与最近图片浏览；不代表 Camera Kit 拍照已验证 |
| 训练六步向导 | 已实现控制面 | 真实 validate/quote/preview，幂等创建 queued Job；不等于训练已执行 |
| 真实训练 | 受 WAVE 执行层阻塞 | queued Job 需要已认证 Training Agent/实际 Provider 后续提交与回写 |
| 测试任务创建 | 未实现，受 WAVE 执行层阻塞 | 后端尚无可审计的 test-job 创建/执行契约；按钮禁用并说明原因 |
| Mock 余额与模拟充值 | Mock | 只写平台测试账本，不代表真实支付、可提现资产或 Provider 钱包 |
| Camera Kit 抽帧与真实 ONNX 推理 | 已实现，未真机验收 | 服务端真实执行 owner-scoped ONNX Runtime CPU；未对特定手机/模型效果背书 |
| 检测框渲染 | 已实现并单测 | cover/contain、crop/scale、镜像、旋转的纯函数 6/6 通过；真机 Surface 几何未验收 |
| 分类/分割/跟踪 | 仅结构化契约 | Top-K、polygon/RLE mask、track id/time 已预留严格类型；完整视觉渲染未实现 |
| 首次隐私门与撤回 | 已实现并编译/单测，未真机验收 | 同意前不恢复会话、不联网、不申请相机；撤回时停止请求并清除 Token、摘要和同意记录 |
| 账号与数据删除申请 | 已实现接口与客户端入口 | 生成可查询请求编号并由人工受理；不表示对象存储、备份及法定保留数据已经删除 |

## 构建与设备

- 产物是 `entry-default-unsigned.hap`，仓库不含 signingConfig、证书私钥或密码。
- 本次桌面环境没有可用 HarmonyOS Phone/模拟器、合法签名与账号，因此没有 signed HAP 安装、启动、权限弹窗或前后台崩溃证据。
- Camera Preview Surface、相机被占用/系统中断、横竖屏与不同 Phone 尺寸尚需真机验收。
- Wrapper 在本机回退到 `E:\DevEco Studio`；其他机器应设置 `DEVECO_STUDIO_HOME`。

## 会话、网络与离线

- 后端只签发 access token，没有 refresh token、refresh API 或服务端撤销接口。真实 401 会清除 Asset Store 凭据并返回登录。
- debug 可切换手机可达 HTTP/HTTPS 地址；release 固定使用构建参数注入的公网 HTTPS `/api/v1` 地址并隐藏改址入口。正式域名、发布证书和公网网关仍未提供。
- 隐私政策、用户协议和删除指南已按个人发布主体mratgnothing、8 人非公司制团队、公开电话和南京联系/注册地址改写，但仍缺生产服务商清单、公开邮箱与正式公网 URL，不能用于正式提交。
- Preferences 只缓存用户、工作区、项目和 Job 摘要；不缓存 Token、密码、原始帧、完整日志、hyperparameters 或 metrics history。
- 离线时可读摘要，所有写操作禁用并标识缓存时间；可手动重试。这不是离线训练或端侧推理。
- 未找到经 API 24 实际编译验证的 ArkTS Socket.IO 客户端，Job 使用前台 5 秒 REST 轮询，进入后台即停止。

## 项目、Job 与执行

- 工作区项目 API 只返回根级项目，文件夹内项目没有在 MVP 递归聚合。
- 移动端可上传单张图片到用户可写数据集；不提供批量数据/模型上传、标注、Workflow Canvas 或模型结构编辑。
- pause/resume/retry/cancel 是服务端固定 schema 的控制面状态迁移，响应标记 `control_plane_only=true`；不能当作训练进程已暂停/恢复的证据。
- cloud stop 会经 Provider adapter 转发，UI 有二次确认；是否真正停止必须以后续 Provider/Job 回写为准。
- Job 日志只返回最近有界 tail，指标历史与日志都限制为服务端最近 100 条；手机不缓存完整内容。

## 计费与 Provider

- `COMPUTE_MOCK_GRANT_ENABLED` 默认 `false`。即使开启，金额也只能为有界整数分，并由 owner-scoped 幂等键和唯一 BillingLedger 编号审计。
- SKU `mock_price`、库存、quote、Provider readiness、preview、preflight 和 simulation 均不保证真实可租、真实价格或已创建云资源。
- AutoDL/ModelArts 的已有后端真实链路不因手机页面存在就自动完成本次真实作业。PAI 仍没有真实账号验收证据。
- release 隐藏 Mock grant 写入口和 Provider/Training Agent 内部诊断；Mock/模拟代码仍保留用于 debug 与服务端受控测试，不代表支付能力。

## 推理

- 客户端按可配 5/2/1/0.5 FPS 抽帧，默认 2 FPS，使用 Image Kit 二次压缩为长边不超过 640、quality 72 的 JPEG；请求未完成时不并发上传。
- RTT 拥堵时会把间隔自适应降至最慢 2 秒，但不是视频流、不是端侧离线推理。
- 服务端接受 JPEG/PNG/WebP、非空且最大 20 MB；解码、ONNX 输入/输出不兼容会返回真实错误，客户端不生成固定预测。
- request id、模型版本、ONNX latency 和服务端总 latency 是真实字段。未独立测得的预处理/后处理分段耗时不会被伪造。
