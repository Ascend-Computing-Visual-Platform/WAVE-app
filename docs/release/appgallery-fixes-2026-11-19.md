# WAVE 2.0.0 审核故障修复记录

报告对象：`com.wavecloud.mobile`，`2.0.0 / 2000000`。截图包含五项失败；第 1、2、5 项共享 `normalizeBase (ApiClient.ts:183:1)` 堆栈，第 3 项为启动白屏，第 4 项为设备声明不合法。

## 根因与修改

1. **正式包地址未解析。** 原始 release 配置把 `@param:waveReleaseApiBaseUrl` 原样写入生成的 BuildProfile。DevEco release 构建成功，但 Pura 90 模拟器启动后白屏，ArkCompiler 日志记录“正式构建缺少 RELEASE_API_BASE_URL”，堆栈与审核截图同为 `ApiClient.ts:183:1`。因此不能用构建成功或进程存活作为启动通过依据。
2. **CI 改坏设备声明。** 源文件是 `phone`，`prepare-openharmony-build.mjs` 却改为 `default`。现保留并校验 `phone`。
3. release 现在配置真实 HTTPS 默认地址，由 `entry/hvigorfile.ts` 显式处理命令行/环境变量覆盖，非法配置在构建阶段失败；保持 release 的四个调试/演示开关关闭，运行时地址约束也保留。
4. 发布流程在签名后、上传前检查实际 APP 内的 HAP、pack.info、ABC 和生成的 BuildProfile。新增回归覆盖压缩内包中的占位符、内外设备声明不一致、debug 包、无效生成配置，以及 CI prepare 后仍保留 phone。
5. 此前相机释放、推理回调及上传缓存改动不是本报告的根因证据。补正了缓存检查对 demo 上传的影响：仅 demo 模式允许模拟缓冲，正式模式缺失真实图片时仍失败。

## 实际验证与边界

- 设备：现有 Pura 90 模拟器，HarmonyOS 6.1 / API 24，x86_64。
- 修复前 release：构建成功，覆盖安装成功，启动白屏，日志复现审核堆栈。
- 修复后：DevEco `assembleApp` release 编译成功。最终 APP 内 HAP 是 HarmonyOS release，设备声明为 phone，真实 API 地址存在，原占位符消失，四个内部开关关闭。
- 修复后覆盖安装保留应用数据；欢迎/隐私页显示正常；点击同意后进入登录页。
- 三次冷启动、三次 Home/返回：UI 树均存在登录页，恢复前后进程号一致，对应进程日志未检出本次异常。
- Python 发布检查回归：7/7 通过；旧 release HAP 被新检查拒绝。
- 静态仓库检查通过；签名凭据未配置的警告仍存在。
- CodeLinter 返回成功，但仍报告 DatasetCollectorPanel 上传循环的 2 个状态访问性能建议；不应描述为“零问题”。
- 命令行 API 覆盖值已在生成的 BuildProfile 中核验；非法占位符、HTTP 地址均在构建阶段被拒绝。
- 本地构建产物为 **unsigned release**，不能直接作为已签名上架包。

证据保存在本地忽略目录 `release-evidence/2026-11-19/`：修复前后 HAP、BuildProfile、hilog、白屏/欢迎页/登录页截图、构建日志与 `smoke/` 每轮页面树和进程日志。正式提交前应保存最终签名包哈希，并使用该包复测。

本次未签名 APP SHA-256：`c53bea09ae3d268bf07235ecd9a4482644147e55c9187f6643e67dfd7b594920`；实际安装的未签名 HAP SHA-256：`cc884040e7f744d89b9e28f96ee59b76e51d7dca21f619ac5a4d9a5e3156a084`。

## 尚需复测

| 报告项 | 当前证据 | 关闭问题所需补充 |
|---|---|---|
| 1 运行兼容、2 稳定性 | 同一报错位置已本地复现；修复后启动回归通过 | API 26 的报告机型云真机复测 |
| 3 启动白屏 | 同设备修复前后截图，修复后可进入登录页 | Pura 80 Ultra/API 26 上复测最终签名包 |
| 4 设备声明 | CI 改写已移除；本地最终 APP/HAP/pack.info 检查通过 | 修改后的 CI 完整运行及 AGC 包解析通过 |
| 5 覆盖升级崩溃 | 初始化共因已修复；同版本覆盖安装保留数据并正常启动 | 使用真实 1.0.0/1000000 包及相同签名，升级到最终新版 |

没有执行登录后的云训练、推理、相机与数据上传完整业务回归，没有执行 AGC 云测或提交审核。没有证据支持“全量测试通过”或“保证没有其他问题”。本次模拟器结果不能替代 HarmonyOS 7/API 26 真机、折叠屏及旧版本升级测试。
