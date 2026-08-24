# AppGallery 资质与发布清单

`EVIDENCE_RECORDED` 表示已有仓库证据或用户确认记录，不代表平台审核已经通过。

| 项目 | 状态 | 当前证据/动作 |
|---|---|---|
| 开发者实名认证 | AGC_REQUIRED | 用户提供的 AGC 实名认证姓名为mratgnothing；平台认证状态仍需在 AGC 人工确认 |
| AGC 服务协议 | AGC_REQUIRED | 用户人工阅读与签署 |
| 发布主体 | EVIDENCE_RECORDED | 用户确认个人发布主体为mratgnothing，法律文本与 App 内文案已统一 |
| Bundle Name | EVIDENCE_RECORDED | 固定 `com.wavecloud.mobile`，脚本门禁 |
| 软件著作权或版权证明 | BLOCKED | 当前暂无软著登记证书或版权资质材料；中国大陆 Phone 应用上架所需真实材料必须由发布者取得 |
| 代理授权书 | NOT_APPLICABLE | 当前按个人原创/团队协作申报；若权利人与发布者不一致则改为 USER_REQUIRED |
| APP 备案 | BLOCKED | 当前暂无备案；面向中国大陆提供互联网信息服务并分发前须完成适用的 APP 备案 |
| 隐私政策公网地址 | BLOCKED | 个人主体版本完成，待补生产服务商、公开邮箱并正式 HTTPS 托管 |
| 用户协议公网地址 | BLOCKED | 个人主体版本完成，待正式 HTTPS 托管 |
| 数据删除地址/流程 | BLOCKED | App/后端请求与时限说明完成；待执行值守和公网地址 |
| 客服与投诉渠道 | EVIDENCE_RECORDED | 公开电话为 [电话已移除]，联系/注册地址已写入法律文本；公开邮箱和服务时段仍待用户提供 |
| 正式域名和 HTTPS | BLOCKED | 未提供真实生产域名和公网验收 |
| 发布证书 | AGC_REQUIRED | 发布主体创建并本地保管 |
| Release Profile | AGC_REQUIRED | 现有应用下创建并本地保管 |
| signed release APP | BLOCKED | 等待生产 URL、Signing Config 和构建 |
| Phone 安装与兼容 | USER_REQUIRED | HarmonyOS 6.1 模拟器 unsigned debug 已安装运行；signed release 仍须在真实 Phone 和关键版本矩阵实测 |
| 图标 | USER_REQUIRED | 原创候选 SVG 存在；品牌权与 AGC 导出确认 |
| 应用截图 | BLOCKED | 必须来自 signed APP 真实设备 |
| 审核账号 | USER_REQUIRED | 最小权限、稳定服务；密码仅填 AGC 私密字段 |
| 年龄分级 | AGC_REQUIRED | 按当前问卷真实填写 |
| 分发地区 | USER_REQUIRED | 结合备案、版权材料、生产后端和数据处理地区确认 |
| 广告披露 | EVIDENCE_RECORDED | 当前代码无广告 SDK/广告位；提交前再次扫描 |
| 真实付费披露 | EVIDENCE_RECORDED | 当前无真实支付，Mock 明确隔离 |
| 版权和商标归属 | BLOCKED | 当前无登记/资质材料；须确认 8 名成员贡献、WAVE 名称、图标及第三方资源授权链 |
| 第三方 SDK 披露 | USER_REQUIRED | 当前客户端仅系统 Kit；生产后端服务商清单必须按部署补充 |
| 算法/生成式 AI/行业资质 | USER_REQUIRED | 当前用户称暂无适用资质；提交前仍须按实际地区、模型和业务复核，不能仅以自我判断替代平台要求 |
