# AppGallery 发布执行指南

当前状态是代码与材料准备分支，不是可提交审核状态。发布主体按以下门禁顺序执行，任一步失败都不得在 AGC 点击正式提交。

1. 审定应用名称、商标/版权、发布主体、隐私政策、用户协议、删除时限、客服和第三方清单。
2. 完成开发者实名认证、AGC 服务协议、版权/授权、APP 备案及适用行业/算法资质判断。
3. 部署 WAVE-cloud 到真实公网域名，配置可信 HTTPS、外部数据库、对象存储、生产 JWT/CORS/Provider 开关，关闭 Mock grant，并完成公网验收。
4. 把法律 HTML 部署到正式 HTTPS 地址，验证无需登录即可访问，并回填 AGC 与 App 内正式链接方案。
5. 在现有 Bundle Name `com.wavecloud.mobile` 对应应用下创建合法 Release 证书和 Profile，不新建替代包名。
6. 在 DevEco Studio 本地 Signing Configs 配置秘密。release 构建默认使用 `https://wave-acvp-cloud.site/api/v1`；如需覆盖，设置 `WAVE_RELEASE_API_BASE_URL`，再运行发布检查与 signed APP 构建。
7. 运行 `verify-package.ps1 -RequireSigned`，记录 commit、版本、SHA-256、大小和构建时间；不得把 unsigned 包改名冒充 signed。
8. 在 HarmonyOS Phone 安装 signed APP，完成 `testing-checklist.md` 全部关键用例并收集真实截图。截图必须脱敏且与提交包同一 commit/版本。
9. 在审核期间保持后端持续可访问，创建最小权限审核账号和真实可展示数据；密码只填 AGC 私密审核字段。
10. 双人复核 AGC 表单、地区、年龄分级、广告/付费声明、截图、图标、隐私 URL、资质和 reviewer guide 后，由用户手动提交。

常用命令：

```powershell
./scripts/release/check-repository-static.ps1
./scripts/release/check-release-readiness.ps1
./scripts/release/build-release.ps1 -AssembleApp
./scripts/release/verify-package.ps1 -PackagePath '<signed.app>' -RequireSigned
./scripts/release/collect-release-evidence.ps1 -PackagePath '<signed.app>'
```
