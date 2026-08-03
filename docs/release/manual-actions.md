# 发布人工操作严格顺序

1. `ORGANIZATION_REQUIRED`：确认发布主体、WAVE 名称/商标/版权、软件著作权或授权链、第三方开源与 SDK 披露。
2. `AGC_REQUIRED`：在现有 `com.wavecloud.mobile` 应用完成实名认证和服务协议；不得新建替代包名。
3. `ORGANIZATION_REQUIRED`：确定是否需要 APP 备案、算法/生成式 AI、教育科研或其他行业资质，并完成适用事项。
4. `ORGANIZATION_REQUIRED`：法务确认隐私政策、用户协议、删除范围/时限、未成年人、跨境、客服和投诉条款。
5. `USER_REQUIRED`：把法律 HTML 部署到无需登录的正式 HTTPS 地址并验证公网访问。
6. `USER_REQUIRED`：部署和验收 WAVE-cloud 正式 HTTPS 后端，关闭 Mock grant，准备最小权限审核账号与真实演示数据。
7. `AGC_REQUIRED`：为现有应用创建合法 Release 证书与 Profile，并安全下载到本机。
8. `USER_REQUIRED`：在 DevEco Studio Signing Configs 手动输入本地路径、alias 和密码；不要提交配置差异。
9. `USER_REQUIRED`：设置真实 `WAVE_RELEASE_API_BASE_URL`，运行 release 检查、signed APP 构建、签名验证与证据收集。
10. `USER_REQUIRED`：在 HarmonyOS Phone 手动响应隐私/Camera 弹窗，执行全部设备清单并拍摄真实脱敏截图。
11. `ORGANIZATION_REQUIRED`：复核截图、图标、文案、客服、审核账号服务时段、数据清理和后端值守安排。
12. `AGC_REQUIRED`：逐项填写 AGC 私密/公开字段，上传 signed APP、图标、真实截图和合法资质。
13. `USER_REQUIRED`：最终双人复核 Bundle、版本、证书、地区、年龄、广告、付费、隐私 URL、资质和审核说明。
14. `AGC_REQUIRED`：用户手动同意协议并提交审核；Codex 不自动点击或绕过确认。
