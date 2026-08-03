# 发布阻塞项

## 阻止 signed release 构建

- `BLOCKED`：未提供真实 `WAVE_RELEASE_API_BASE_URL`；示例域名不得用于发布。
- `USER_REQUIRED`：未在本地 DevEco Signing Configs 配置合法 Release 证书、Profile、store、alias 和密码。

## 阻止“可以提交审核”声明

- `BLOCKED_BY_DEVICE`：无 connected HarmonyOS Phone/模拟器验收证据，无 signed APP 安装、关键功能结果和真实截图。
- `BLOCKED_BY_BACKEND`：无公网持续在线、可信 HTTPS 的 WAVE-cloud 生产环境及外部网络验收；生产域名、审核服务时段和推理模型未确认。
- `ORGANIZATION_REQUIRED`：隐私/协议/删除 HTML 未经主体与法务确认，也没有正式公网 URL。
- `USER_REQUIRED`：审核账号未在安全环境创建/验收；密码不能进入 Git。
- `ORGANIZATION_REQUIRED`：发布主体、版权/软著或授权、APP 备案、商标、地区、年龄分级、第三方披露和适用行业/算法资质未确认。
- `AGC_REQUIRED`：证书/Profile、AGC 表单、图标、真实截图、私密审核字段和提交确认未完成。

## 不属于完成证据

unsigned HAP、ArkTS 编译、Mock 余额、queued Job、quote、preview、Provider readiness、simulation、测试任务占位和本地 OAuth 都不能替代 signed Phone 安装、公网生产后端、真实执行或 AppGallery 审核。
