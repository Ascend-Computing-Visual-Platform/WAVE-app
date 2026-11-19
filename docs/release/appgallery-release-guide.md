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

## GitHub Release 自动发布

`.github/workflows/appgallery-release.yml` 只在 GitHub Release 状态为 `published` 时触发，预发布（prerelease）会跳过。流程为：Ubuntu 下载公开的 OpenHarmony 6.1-LTS SDK → `assembleApp` 构建 → `hap-sign-tool` 用 AGC 证书签名 HAP/APP → `verify-app` 校验 → 上传 AGC → 等待包解析 → 用 Release 正文作为 What's New → 提交审核。

Repository secrets：

- `WAVE_SIGNING_P12_BASE64`、`WAVE_SIGNING_P7B_BASE64`、`WAVE_SIGNING_CHAIN_PEM_BASE64`
- `WAVE_SIGNING_STORE_PASSWORD`、`WAVE_SIGNING_KEY_ALIAS`、`WAVE_SIGNING_KEY_PASSWORD`
- `AGC_SERVICE_ACCOUNT_JSON`：AGC 服务账号 JSON 原文或 base64

Repository variables：

- `AGC_APP_ID`：默认 `6917612654119139787`
- `AGC_PUBLISH_ENABLED`：设为 `true` 才会上传并提交审核；未设置时只构建、签名和校验，并上传签名 APP artifact

发布步骤：更新 `AppScope/app.json5` 版本 → 提交 → 创建 tag → 在 GitHub 创建并 publish release（正文写 What's New）。发布 Release 后会自动构建并提交审核；不要在同一次发布中重复触发。

注意：CI 产出的是 OpenHarmony runtime 包（API 23），与商店现有 1.0.0 的 HarmonyOS runtime 不同。需要严格 HarmonyOS runtime 时，必须在 Windows/macOS 的 DevEco Studio 本地构建并签名。

2026-11-19：CI 不再把 `phone` 改为 `default`。签名完成后、上传之前，新增 Python 3 包检查，解压检查 APP 内每个 HAP 的设备类型、release 标记、编译后 API 字符串及生成的 BuildProfile；失败时终止发布。该检查不替代签名校验、云真机测试或审核。公开 OpenHarmony SDK 修改后的完整 CI 流程尚需在 CI 验证；若 SDK 不支持 `phone`，应改用 HarmonyOS 构建环境，不能改回 `default` 绕过。

本地检查最终包和启动回归（Python 3）：

```powershell
python -B -m unittest discover -s scripts/release -p 'test_*.py'
python scripts/release/check-appgallery-package.py '<release.app>' --build-profile entry/build/default/generated/profile/default/BuildProfile.ets
python scripts/release/smoke-emulator.py --hdc '<SDK>/toolchains/hdc.exe' --target '<hdc target>' --output release-evidence/startup-smoke
```

启动脚本要求已安装 WAVE 且处于未登录状态，执行三次冷启动和三次 Home/返回；同时检查页面树与当前进程日志。它不会安装应用、清除数据、同意隐私协议或登录。完整验收范围见 [本次审核修复记录](appgallery-fixes-2026-11-19.md)。


