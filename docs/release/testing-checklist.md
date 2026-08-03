# AppGallery 发布测试清单

## 自动检查

- [x] OHPM install。
- [x] ArkTS/API 24 debug 编译与 unsigned HAP 打包。
- [x] 静态 Bundle/版本/Phone-only/权限/release flags/开发地址/签名文件/大文件/秘密检查。
- [x] 删除申请认证、二次确认、幂等、查询、撤销和即时删除默认关闭 pytest。
- [x] Hypium 全量：坐标、数据集服务、隐私版本、会话清理、脱敏；12/12 通过。
- [x] CodeLinter；26 个 ArkTS 源文件及项目汇总零缺陷。
- [ ] 参数化 release ArkTS 编译。
- [ ] signed release APP 构建与签名验证。
- [x] WAVE-cloud 删除专项、迁移专项与全量 pytest；596 passed、2 skipped。

## Phone/模拟器验收

模拟器不可用时所有项保持未勾选并记录 `BLOCKED_BY_DEVICE`。本次 HarmonyOS 6.1 模拟器可用，已完成 unsigned debug 隐私门禁与基础生命周期；signed release 与真实 Phone 仍记录为 `BLOCKED_BY_SIGNED_PHONE`。

- [ ] 记录设备型号、HarmonyOS 版本、App 版本、commit、APP SHA-256。
- [ ] signed APP 安装、冷启动和应用重启。
- [ ] 首次隐私说明；查看政策/协议；暂不同意时不联网/不恢复/不申请权限；同意后继续；政策升级重新同意。
- [ ] 登录成功/失败、会话恢复、401、退出及 Asset Store/摘要清理。
- [ ] 项目/任务/指标/有限日志加载，queued 和控制面文案准确。
- [ ] 离线、恢复联网、超时、取消和错误重试。
- [ ] Picker 选择/取消、格式/大小限制、二次确认、上传后的临时资源释放。
- [ ] 摄像头用途说明后才授权；允许、拒绝、永久拒绝引导；开始/停止推理；离页、返回、前后台、Surface 重建和应用重启。
- [ ] 停止后无继续上传、无原帧缓存、无敏感日志；Camera Session/Surface/timer/request 释放。
- [ ] 检测框坐标、方向、镜像、帧率、拥堵降速、内存、发热和网络流量。
- [ ] 深色模式、安全区、字体放大、朗读、点击区域、空/错/加载状态。
- [ ] 隐私中心、撤回同意、删除申请编号与查询状态。

未完成设备验收，不得进入正式提交审核阶段。
