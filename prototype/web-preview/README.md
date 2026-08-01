# WAVE Camera Web Preview

这是 Vedaru 创建的 WAVE Camera 浏览器原型，用于在没有 HarmonyOS 设备时快速验证数据集选择、浏览器摄像头和单图上传交互。它不是正式 HarmonyOS 客户端，也不构成 Phone Camera Kit 验收证据。

```powershell
node server.js
# http://localhost:3333
```

仅在本机或受控开发网络使用。JWT 只保存在当前浏览器标签页的 `sessionStorage`；关闭标签页后失效。生产客户端位于仓库根目录并使用 Asset Store Kit。
