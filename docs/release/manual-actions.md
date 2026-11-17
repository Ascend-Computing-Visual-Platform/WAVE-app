# 发布人工操作严格顺序

1. `AGC_REQUIRED`：已提供个人开发者实名认证姓名mratgnothing；在现有应用中人工确认实名认证状态有效且姓名完全一致。
2. `AGC_REQUIRED`：在现有 `com.wavecloud.mobile` 应用人工阅读并签署服务协议；不得新建替代包名。
3. `USER_REQUIRED`：梳理 8 名成员的代码、图标、名称和第三方资源权利，取得 AGC 对中国大陆 Phone 应用要求的真实软件版权/授权材料；当前“暂无软著/版权资质”是发布阻塞，不得伪造。
4. `USER_REQUIRED`：按实际分发地区完成 APP 备案和平台要求的适用资质复核；当前暂无备案。
5. `USER_REQUIRED`：个人发布者最终确认隐私政策、用户协议、删除范围/时限、未成年人、跨境、客服和投诉条款；需要时请专业人员复核。
6. `USER_REQUIRED`：提供可公开客服邮箱，并把法律 HTML 部署到无需登录的正式 HTTPS 地址。
7. `USER_REQUIRED`：部署并验收 WAVE-cloud 正式公网 HTTPS 后端，补充生产服务商清单，关闭 Mock grant，准备最小权限审核账号与真实演示数据。
8. `AGC_REQUIRED`：为现有应用创建合法 Release 证书与 Profile，并安全下载到本机。
9. `USER_REQUIRED`：在 DevEco Studio Signing Configs 手动输入本地路径、alias 和密码；不要提交配置差异。
10. `USER_REQUIRED`：运行 release 检查、signed APP 构建、签名验证与证据收集。release 默认使用 `https://wave-acvp-cloud.site/api/v1`，如需覆盖再设置 `WAVE_RELEASE_API_BASE_URL`。
11. `USER_REQUIRED`：在真实 HarmonyOS Phone 手动响应隐私/Camera 弹窗，执行设备清单并拍摄真实脱敏截图。
12. `USER_REQUIRED`：复核截图、图标、文案、客服、审核账号服务时段、数据清理和后端值守安排。
13. `AGC_REQUIRED`：逐项填写 AGC 私密/公开字段，上传 signed APP、图标、真实截图和合法资质。
14. `USER_REQUIRED`：由至少两名团队成员复核 Bundle、版本、证书、地区、年龄、广告、付费、隐私 URL、资质和审核说明。
15. `AGC_REQUIRED`：用户手动同意协议并提交审核；Codex 不自动点击或绕过确认。
