# 荒岛：别往北岸飞

横版像素荒岛生存（Godot 4.3 / GL Compatibility，OpenGL ES 3.0 优先，自动降级 GLES2）。

- 16px 瓦片整数倍放大，纹理过滤 NEAREST，无 mipmap
- 手柄为主输入（热插拔 + 键位重映射持久化），无手柄自动切触屏虚拟键
- 局域网联机（UDP 广播发现 + TCP 连接 + 延迟测量，MC 1.8.9 风格服务器列表）
- 启动器式更新检测（GitHub Releases API 比对版本，可直接下载 APK）
- 叙事闭环：无逃脱结局，北岸是循环发生的位置

## 构建

见 `BUILD.md`。推 tag 触发 CI 出包：

```bash
git tag v2.3.0 && git push origin v2.3.0
```
