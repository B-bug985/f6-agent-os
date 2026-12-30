# 开发与构建

## 1. 环境

- **Zig 0.13.0**（编译两个 helper；本机用 `zig-windows-x86_64-0.13.0` 交叉编译）
- **Qt 5.12**（仅设备端运行 `qmlscene`；开发机不需要 Qt）
- **ADB / platform-tools**
- **Python 3.9+**（仅 `scripts/` 与 `patches/`）
  - `pip install requests Pillow`（壁纸抓取/生成）
- 一台可 root ADB 的 F6（见 INSTALL.md）

## 2. Helper 构建

源码：`f6app/media_server.zig`、`f6app/voice_server.zig`。静态 aarch64：

```sh
zig build-exe f6app/media_server.zig -target aarch64-linux-musl -OReleaseFast -fstrip -femit-bin=f6app/media_server
zig build-exe f6app/voice_server.zig -target aarch64-linux-musl -OReleaseFast -fstrip -femit-bin=f6app/voice_server
```

注意：

- `voice_server` 的 HTTP 客户端用了 Zig 0.13 的 `std.http.Client.fetch`；TTS 抓取在设备上走 `wget` 兜底（Baidu HTTPS 在 Zig TLS 下握手失败；这是设备/版本相关现象）。
- `media_server` 的 B 站/网易云 TLS、GStreamer 管线是设备端验证过的；不同平台/版本可能需要调整 `std.http` API 或证书路径。
- 交叉编译不需要设备；推上去后重启（或 `killall` + 重新启动）生效：

```sh
adb push f6app/media_server /userdata/f6app/media_server
adb push f6app/voice_server /userdata/f6app/voice_server
adb shell 'chmod 755 /userdata/f6app/media_server /userdata/f6app/voice_server; reboot'
```

## 3. QML 开发

- 应用是纯 QML 文件（无 qrc/无编译步骤）。改完直接推：

```sh
adb push f6app/ChatPage.qml /userdata/f6app/ChatPage.qml
adb shell 'killall qmlscene; cd /oem && ./scanpen &'   # 不推荐：会接原厂启动链
# 推荐直接重启
adb reboot
```

- 也可以单独跑页面/覆盖层做离屏测试（不会动前台启动器）：

```sh
adb push your_test.qml /userdata/f6app/
adb shell 'cd /userdata/f6app && QT_QPA_PLATFORM=offscreen QML2_IMPORT_PATH=/usr/qml LD_LIBRARY_PATH=/usr/lib:/oem QV4_FORCE_INTERPRETER=1 timeout 12 qmlscene your_test.qml'
```

  - `test_*.qml` 测试文件**不在仓库里**（避免提交个人测试/截图）；README 的截图来自离屏/实机渲染。
  - 帧缓冲/视频层在离屏下不显示（`win0` 硬件平面不进 `grabToImage`），相机/视频只能用实机确认。
- **坑**：
  - Qt 5.12 的 `font.pixelSize` 必须是整数，写 `9.5` 会报 `Invalid property assignment`。
  - `Item.visible` 是层级继承的；隐藏父项时 `visible` 读取仍可能为 true？注意内部状态判断；`InputSheet` 用显式 `visible` 和 `hide()` 处理。
  - 透明页面在离屏 `grabToImage` 中会渲染成黑底/无背景；要截图请用完整 `launcher.qml`（含 `WallpaperBackground`）或给测试根加背景。
  - 不要在 `Component.onCompleted` 里同步递归/立即触发 close 逻辑；`onVisibleChanged` 只在可见性变化时触发。
  - 颜色/尺寸常量集中在 `Theme.js`；Claude 标志用 `icons/claude-logo-*.svg`。

- 图标：`AppIcon { name: "camera"; tone: "claudeDark" }` 对应 `icons/camera-claudeDark.svg`。新增图标沿用 `<name>-<tone>.svg` 命名。通用图标来自 Lucide（ISC）；Claude 星芒为 Simple Icons 改色副本（见 THIRD_PARTY_NOTICES.md）。

## 4. 代码结构速查

| 文件 | 职责 |
| --- | --- |
| `launcher.qml` | AgentShell：单壁纸层、四页、导航、`hideMedia`、`bgSpec` |
| `Chrome.qml` | 侧栏/顶栏、电量/时间/WiFi、拍照/扫题/新对话、Claude 标识 |
| `ChatPage.qml` | 首页/线程/输入/拍照/扫题/语音小球入口；DeepSeek 对话请求；`systemPrompt` |
| `VoiceOrb.qml` | 黑底语音小球：录音/ASR/对话/TTS/动画/状态机；`speechEnabled` 开关 |
| `InputSheet.qml` + `KeyButton.qml` | 960×288 全屏键盘、拼音候选、语音、ASR |
| `ScanOverlay.qml` | 拍照/扫题取景层（512×288 左取景 + 右面板） |
| `MusicPage.qml` | 网易云搜索/列表/播放/音量/扫码 |
| `BilibiliPage.qml` | B 站搜索/UP 主/空间/播放器/音量/扫码 |
| `ToolsPage.qml` | 工具箱、关于设备、背景面板、图库、屏幕测试 |
| `WallpaperBackground.qml` | 壁纸底层（`color:#...` / `image:...` + 42% 纸纱） |
| `VolumeControl/VolumeKeypad` | 音量条/数字键盘 |
| `QrLoginOverlay/QrCode/qrcode.js` | 扫码登录浮层 + 二维码 |
| `Theme.js` | 颜色、字体、圆角等设计 token |
| `media_server.zig` | 音乐/B 站/相机/音量/背景/壁纸 API + 硬件视频层 |
| `voice_server.zig` | 录音/ASR/音频路由/TTS |

## 5. 发布打包

Release 由维护者手工构建（不依赖 CI）：

1. 确认 `f6app/` 里没有密钥/Cookie/缓存/测试文件/ACG 壁纸（`.gitignore` 已排除）。
2. 跑一次 `scripts/make_starter_wallpapers.py` 保证 starter 4 张存在；**不要**把 `scripts/fetch_wallpapers.py` 抓的 `acg-*` 打进包。
3. 更新 `CHANGELOG.md`、README 的版本/截图。
4. 打包（示例）：

```sh
# 在仓库上一级，把仓库不包含 .git 的副本打成 zip；或直接 zip 仓库并排除 .git
git archive --format=zip --prefix=F6-Agent-OS-v1.0.0/ -o dist/F6-Agent-OS-v1.0.0.zip HEAD
sha256sum dist/F6-Agent-OS-v1.0.0.zip > dist/SHA256SUMS.txt
```

5. 在 GitHub Releases 上传 zip 与 `SHA256SUMS.txt`，写明已知限制（TTS 默认关闭、壁纸需脚本抓取等）。

## 6. 调试小抄

```sh
# 启停与状态
adb shell 'pidof qmlscene media_server voice_server'
adb shell 'tail -50 /tmp/voice_server.log; tail -50 /tmp/media_server.log; tail -20 /userdata/f6apptest.log'
adb shell 'wget -qO- http://127.0.0.1:8765/ping; echo; wget -qO- http://127.0.0.1:8765/speak/status; echo'
adb shell 'wget -qO- http://127.0.0.1:8766/launcher/wallpapers | head -c 300; echo'

# 相机 win0 / 硬件层
adb shell 'cat /sys/kernel/debug/dri/0/summary | grep -A8 win0-0'

# 音频/麦克风
adb shell 'wget -qO- http://127.0.0.1:8765/audio/off; wget -qO- http://127.0.0.1:8765/speak/stop'
adb shell 'amixer -c 0 sget "Capture MIC Path"; amixer -c 0 sget "Playback Path"'

# 电池
adb shell 'for f in ac/online usb/online battery/capacity battery/current_now battery/status; do echo "$f=$(cat /sys/class/power_supply/$f)"; done'
```

## 7. 提交约定

- 不提交：密钥、Cookie、设备序列号/IP、固件镜像、`scanpen_patched*`、`acg-*.jpg`、个人截图/测试脚本。
- 改 UI 时保持 960×288 与现有层级；改动 overlay z 顺序时检查 `VoiceOrb`/`ScanOverlay`/`InputSheet`/图库/关于页。
- 改 helper 端点时同步更新 `docs/ARCHITECTURE.md` 和 README 的端点表。
- 文案避免在 AI prompt 里预设用户身份（例如不要写“你是学生/适合学生阅读”）；当前 `systemPrompt` 与 `VoiceOrb` prompt 均为通用表述。
