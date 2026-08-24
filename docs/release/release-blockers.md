# WAVE-app 当前发布阻塞项

> 状态日期：2026-08-24。历史审计中的“无公网后端、无 signed APP”等结论若与本页冲突，以本页和当前代码/产物为准。

## 已关闭的代码/构建阻塞

- Release API 已固定为 `https://wave-acvp-cloud.site/api/v1`，release 构建不允许 localhost、私网地址或占位参数。
- tracked `build-profile.json5` 保持 `signingConfigs=[]`；合法签名配置仅存在于被 Git 忽略的 `local-signing.json5`，发布脚本临时注入并在 `finally` 恢复 tracked 文件。
- 2026-08-24 当前源码已完成 CodeLinter、Hvigor unit tests、release APP 构建和密码学签名验证。
- 当前 signed APP：`build/outputs/default/WAVE-app-default-signed.app`。
- 当前 SHA-256：`212DC38D868F92B1610EA36526EA7CFA7BBB42FFC6EE918B7C549ABB7846CF4B`。
- 公网首页、隐私政策、用户协议和数据删除指南均已通过 HTTPS 返回 HTTP 200。

## 仍阻止“可以提交最终审核/比赛真机闭环”的项目

### P0：真实 HarmonyOS Phone

`USER_REQUIRED`：把当前 signed APP 安装到真实 HarmonyOS Phone，并录像/截图验证：

1. 首次隐私同意门禁；
2. 登录生产 WAVE-cloud；
3. 项目/任务读取；
4. Camera 权限申请、拒绝和重新授权；
5. 真实相机预览；
6. 选择真实 ONNX 服务并完成图片/摄像头推理；
7. bbox/结果展示；
8. 退出、撤回同意、401 清理；
9. 深色模式、安全区和前后台恢复。

模拟器、unsigned HAP、ArkTS 编译和 signed package 本身不能替代真实 Phone 验收。

### P0：生产后端数据库

当前公网静态站、法律页和部分无数据库 API 可达，但数据库依赖路径曾出现超时。WAVE-cloud 已加入数据库 driver-level fail-fast；正式演示前仍须恢复生产数据库连接，并确认 `/health`、登录和核心项目 API 稳定。

### P1：AppGallery/发布主体人工事项

以下事项不能由代码自动完成：

- AGC 开发者、协议、证书/Profile 与应用资料最终确认；
- APP 备案、版权/软著或平台实际要求的权利证明；
- 真实市场截图、年龄分级、分发地区、审核账号和审核说明；
- 团队贡献、名称/图标及第三方资产授权链复核；
- 由发布责任人在 AGC 人工确认并提交审核。

## 不属于完成证据

Mock balance、quote、readiness、queued Job、simulation、Provider payload preview、测试任务占位、unsigned HAP 或只有包签名而无真机运行，都不得描述为真实端到端交付。
