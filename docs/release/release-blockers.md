# 发布阻塞项

## 阻止 signed release 构建

- `RESOLVED`：release 构建默认使用 `https://wave-acvp-cloud.site/api/v1`；仍可用 `WAVE_RELEASE_API_BASE_URL` 覆盖。
- `USER_REQUIRED`：未在本地 DevEco Signing Configs 配置合法 Release 证书、Profile、store、alias 和密码。

## 阻止“可以提交审核”声明

- `BLOCKED_BY_SIGNED_PHONE`：HarmonyOS 6.1 模拟器上已验证 unsigned debug 安装与启动，但尚无 signed APP 在真实 Phone 的安装、关键功能矩阵和正式截图证据。
- `BLOCKED_BY_BACKEND`：生产域名已确定为 `https://wave-acvp-cloud.site`，公网 `/health` 可访问；仍需完成持续在线、外部网络验收、审核服务时段和推理模型可用性确认。
- `USER_REQUIRED`：隐私/协议/删除 HTML 已按个人发布者mratgnothing改写，生产服务商清单和公开邮箱仍需补齐；正式公网 URL 已确定为 `https://wave-acvp-cloud.site`。
- `USER_REQUIRED`：审核账号未在安全环境创建/验收；密码不能进入 Git。
- `BLOCKED`：个人发布主体已确认，但当前暂无软件著作权/版权资质和 APP 备案；名称、图标、8 名成员贡献授权链、地区、年龄分级、第三方披露和适用行业/算法资质仍需真实确认。
- `AGC_REQUIRED`：证书/Profile、AGC 表单、图标、真实截图、私密审核字段和提交确认未完成。

## 不属于完成证据

unsigned HAP、ArkTS 编译、Mock 余额、queued Job、quote、preview、Provider readiness、simulation、测试任务占位和本地 OAuth 都不能替代 signed Phone 安装、公网生产后端、真实执行或 AppGallery 审核。
