# HarmonyOS Release 签名指南

仓库不包含也不生成正式证书、Profile、私钥或密码。`build-profile.json5` 保持 `signingConfigs=[]`，以避免共享配置泄密；当前工具链没有采用可验证且无需改动该文件的环境变量自动签名方案，因此正式签名由发布主体在 DevEco Studio 本地手动配置。

## 准备

- 在现有 AGC 应用 `com.wavecloud.mobile` 下完成发布主体认证并创建合法 Release 证书/Profile。
- 将材料放在本机受控目录；可使用仓库 `signing/`，其内容默认忽略。
- 可参考 `signing/signing-env.example.ps1` 的变量名，但不得把真实值写入仓库、聊天、日志或 CI。

变量：`WAVE_SIGNING_STORE_FILE`、`WAVE_SIGNING_STORE_PASSWORD`、`WAVE_SIGNING_KEY_ALIAS`、`WAVE_SIGNING_KEY_PASSWORD`、`WAVE_SIGNING_CERT_FILE`、`WAVE_SIGNING_PROFILE_FILE`。

## DevEco Studio 本地操作

1. Open WAVE-app，进入 Project Structure / Signing Configs。
2. 新建仅本地使用的 release signing config，选择合法 store、alias、certificate 和 Release Profile，密码只输入 IDE 安全字段。
3. 将 product `default` 的 release 构建关联到该 signing config；确认 Bundle Name 仍为 `com.wavecloud.mobile`。
4. 不提交由 IDE 写入且含本地路径/秘密的 `build-profile.json5` 变化；构建后复核 `git diff`。
5. 在受控 PowerShell 会话设置正式 API 与签名变量，执行发布脚本。

缺少任一变量或本地 Signing Config 时脚本必须输出 `BLOCKED: release signing credentials are not configured`，不得静默生成 unsigned 包并称为正式发布包。

## 验证与保管

对 signed APP/HAP 运行 `verify-package.ps1 -RequireSigned`，记录 SHA-256。安装到 Phone 后核对包名、版本和证书指纹。signed 包、证书、Profile 和证据存放位置与访问权限：[需要发布主体确认]。默认不上传 GitHub Actions artifact。
