# 本地签名材料

HarmonyOS Release 签名材料只能保存在本机，不得进入 Git、比赛源码 ZIP、日志或截图。

## 当前约定

仓库中 tracked `build-profile.json5` 必须保持：

```json5
"signingConfigs": []
```

本机实际签名配置使用仓库根目录：

```text
local-signing.json5
```

该文件已由 `.gitignore` 忽略。它可以包含 DevEco/HarmonyOS 所需的 keystore、profile、certificate 路径与密码，但不得提交。

发布脚本：

```powershell
powershell -ExecutionPolicy Bypass -File scripts/release/build-release.ps1 -AssembleApp
```

流程会：

1. 执行 release readiness 检查；
2. 确认 `local-signing.json5` 存在、未被跟踪且被 `.gitignore` 覆盖；
3. 确认 tracked `build-profile.json5` 没有本地修改；
4. 仅在构建期间临时注入本地 signing profile；
5. 运行依赖安装、Code Linter 和测试；
6. 构建 Release APP/HAP；
7. 使用 DevEco `hap-sign-tool.jar` 做密码学签名验证；
8. 在 `finally` 中恢复干净的 tracked `build-profile.json5`。

不要手工把签名配置粘回 tracked `build-profile.json5`。如果发布脚本失败，先确认 tracked profile 已恢复，再处理签名工具/证书问题。

## 禁止提交

包括但不限于：

- `.p12` / `.p7b` / `.cer` / `.pem` / `.key` / `.jks` / `.keystore` / `.profile`；
- store password / key password；
- 华为账号、AGC Cookie、OAuth secret；
- 任何带真实 Secret 的 `.env` 或本地脚本。

最终比赛源码必须从 clean release commit 导出，不包含 `.git` 和本地签名文件。
