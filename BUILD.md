# 构建指南 · LostIsland（荒岛：别往北岸飞）

版本 **2.3.0**｜包名 `com.lostisland.game`｜架构 `arm64-v8a` + `armeabi-v7a`

---

## 0. 技术栈说明

本项目最终采用 **Godot 4.3（GL Compatibility 渲染后端）**。
渲染路径即 OpenGL ES 3.0（移动端默认），设备不支持时引擎自动降级 GLES2；
像素完美通过 `2d/snap/*` + 纹理过滤 NEAREST + 关闭 mipmap 实现。

> 历史说明：最初的 C++ / OpenGL ES / NDK 方案与 Unity 方案均因构建链不可用被替换，
> 现版本为可稳定出包的技术栈。

---

## 1. 环境要求

| 组件 | 版本 | 说明 |
|---|---|---|
| Godot | 4.3-stable | 编辑器 + 导出模板（同一版本，缺一不可） |
| Android SDK | platform-tools / platforms;android-34 / build-tools;34.0.0 | |
| Android NDK | 23.2.8568313 | Godot 4.3 官方推荐 |
| JDK | 17 | Gradle 与 apksigner 需要 |
| 磁盘 | ≥ 8 GB | 导出模板约 1.07 GB |

---

## 2. 一键构建（推荐：GitHub Actions）

工作流在 `.github/workflows/build.yml`，无需本地环境。

### 2.1 手动触发
仓库 → Actions → `Build APK` → `Run workflow`。

### 2.2 打 Tag 触发并自动发 Release

```bash
git tag v2.3.0
git push origin v2.3.0
```

CI 会依次执行：

1. 下载 Godot 4.3 编辑器 + `Godot_v4.3-stable_export_templates.tpz`
   （解压到 `~/.local/share/godot/export_templates/4.3.stable/`）
2. 安装 JDK 17、Android SDK、NDK 23.2.8568313
3. 用 `keytool` 生成 `release.keystore`
4. `godot --headless --import` 导入资源
5. `godot --headless --export-release "Android" build/game.apk`
6. `zipalign -p 4` + `apksigner sign` + `apksigner verify`
7. 上传 artifact `game-apk`；tag 构建时自动附加到 Release

---

## 3. 本地构建

```bash
# 1) 导出模板就位
mkdir -p ~/.local/share/godot/export_templates/4.3.stable
curl -L -o /tmp/tpl.tpz \
  https://github.com/godotengine/godot/releases/download/4.3-stable/Godot_v4.3-stable_export_templates.tpz
unzip -q /tmp/tpl.tpz -d /tmp/tplx
cp /tmp/tplx/templates/* ~/.local/share/godot/export_templates/4.3.stable/

# 2) 环境变量
export ANDROID_HOME=$HOME/Android/Sdk
export ANDROID_SDK_ROOT=$ANDROID_HOME
export JAVA_HOME=/usr/lib/jvm/java-17-openjdk-amd64

# 3) 导入 + 导出
godot --headless --path . --import
mkdir -p build
godot --headless --path . --export-release "Android" build/game.apk

# 4) 对齐 + 签名
BT=$ANDROID_HOME/build-tools/34.0.0
$BT/zipalign -f -p 4 build/game.apk build/game.aligned.apk
$BT/apksigner sign --ks release.keystore --ks-key-alias lostisland \
  --ks-pass pass:lostisland2024 --key-pass pass:lostisland2024 \
  --out build/game.apk build/game.aligned.apk
$BT/apksigner verify --print-certs build/game.apk
```

---

## 4. 签名配置

`export_presets.cfg` 中已指定：

```ini
keystore/release="release.keystore"
keystore/release_user="lostisland"
keystore/release_password="lostisland2024"
package/unique_name="com.lostisland.game"
version/code=203
version/name="2.3.0"
architectures/armeabi-v7a=true
architectures/arm64-v8a=true
```

自行生成密钥（10,000 天有效）：

```bash
keytool -genkeypair -v -keystore release.keystore -alias lostisland \
  -keyalg RSA -keysize 2048 -validity 10000 \
  -storepass lostisland2024 -keypass lostisland2024 \
  -dname "CN=LostIsland, OU=Game, O=LostIsland, L=NA, ST=NA, C=CN"
```

> ⚠️ 丢了 keystore 就无法覆盖安装旧版本，务必自己备份。

---

## 5. 版本号约定

更新版本时要同时改三处，否则更新检测会失效：

1. `project.godot` → `config/version="x.y.z"`
2. `scripts/GState.gd` → `APP_VERSION = "x.y.z"`
3. `export_presets.cfg` → `version/name` + `version/code`（递增整数）
4. `scripts/Net.gd` → `GAME_VER`（联机版本需一致）

然后 `git tag vX.Y.Z && git push origin vX.Y.Z`。

---

## 6. 目录结构

```
.
├── project.godot            # 工程配置（GL Compatibility）
├── export_presets.cfg       # Android 导出预设（双 ABI + 签名）
├── icon.png
├── scenes/Main.tscn         # 入口场景
├── scripts/
│   ├── GState.gd            # 全局状态 + 生存数值 + 版本号
│   ├── World.gd             # 260×150 瓦片世界生成 / 挖掘 / 雾区
│   ├── Player.gd            # 12 帧动画 + 手写 AABB 碰撞
│   ├── InputManager.gd      # 键鼠 / 手柄 / 触屏三源 + 重映射持久化
│   ├── Net.gd               # UDP 广播发现 + TCP 连接 + 延迟
│   ├── Updater.gd           # GitHub Releases 更新检测
│   ├── SaveSystem.gd        # 单存档位
│   ├── PhaseManager.gd      # 叙事状态机（数据驱动）
│   ├── Inventory.gd
│   ├── Main.gd              # 主循环 / 状态切换 / 制作 / 结局
│   ├── MenuScreens.gd       # 主界面 / 设置 / 更新页
│   ├── MPList.gd            # MC 1.8.9 风格服务器列表
│   ├── HUD.gd               # 生存条 / 背包 / 制作 / 触屏按键
│   └── Ending.gd            # 结局 + 彩蛋时间轴
├── data/
│   ├── recipes.json         # 10 条配方
│   └── story_flags.json     # 6 阶段 / 5 线索
├── assets/
│   ├── sprites/{player,tiles,props}.png + atlas.json
│   └── fonts/NotoSansSC.otf
└── .github/workflows/build.yml
```

---

## 7. 常见问题

| 现象 | 原因 / 处理 |
|---|---|
| `No export template found` | 模板目录必须是 `4.3.stable`，且文件名精确 |
| 导出后闪退 | 检查是否用了 `Image.load_from_file("res://…")`，导出包内必须走 `load()` |
| 安装包异常 / 解析失败 | 签名不一致，先卸载旧版；或未 zipalign |
| 联机搜不到房间 | 同一 Wi-Fi、UDP 27016 未被拦截、版本号一致 |
| 云存档 / user 目录 | Android：`/data/data/com.lostisland.game/files/` |
