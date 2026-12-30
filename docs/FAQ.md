# 常见问题（FAQ）

### 为什么不用 960×480 / 全屏？
试过。960×480 的 QML 在这个 480×960 物理屏上会**超出可见区域**，而且元素更多、软件渲染更卡；用户实机反馈“撑开屏幕、超级卡”。最终回退到 **960×288**（QPM 旧参数），所有页面按 960×288 重排。不要改回 480。

### 为什么 GPU 没加速？能开吗？
当前 UI 是 `qmlscene` + `linuxfb` **软件渲染**；GPU governor 是 performance，但 Qt 没走 Mali-G31。要 GPU 加速需要把显示栈迁到 Weston + `wayland-egl`（设备上已有 Weston 3.0 与 mali 库，但没有 eglfs；DRM 被 Weston/原厂占用）。这不是一个开关，且会与现有硬件视频层/相机方案冲突。该方向按用户要求暂停，**不在 v1.0.0 范围**。

### 为什么一直显示“充电中”？
设备 `battery/status` 拔电后仍报 `Charging`/`Full`。已改为 `ac/online` 或（`usb/online` 且 `current_now > 250000`）。电脑 USB 的 71–151 mA 小电流不算充电，全拔掉显示「使用中」，墙充显示「充电中」。  
如果你的墙充只走 USB 且电流低于 250 mA（接近满电时可能出现），可能显示「使用中」；可调整 `Chrome.qml`、`ToolsPage.qml` 里的阈值。顶栏只显示电量百分比，不写“充电中”；「关于设备」里显示充电/使用中。

### 语音小球点不开 / 黑屏？
- v1.0.0 已修复：`ChatPage.openVoiceOrb()` 直接调用 `voiceOrb.open()`，不再依赖父级信号转发（之前通过 `Loader` 加载 `launcher.qml` 时该信号不自动转发）。
- 若仍打不开：确认 `/userdata/f6app/VoiceOrb.qml` 存在；重启后试；用 `adb shell 'wget -qO- http://127.0.0.1:8765/ping'` 确认 voice_server 在跑；看 `/tmp/voice_server.log`。
- 页面是纯黑+中间橙色球；点左上「‹ 返回」退出。进入后等 1–2 秒麦克风才就绪。

### 为什么小球不朗读 / 没有声音？
**朗读默认关闭**：`VoiceOrb.qml` 的 `speechEnabled: false`。当前回复只显示文字，不调用 TTS；这样可以避免突然出声（尤其半夜）。  
之前测试的百度/有道 TTS 音色用户不满意；**DeepSeek 手机端的朗读音色尚未接入**（需要确认其 TTS 接口/授权），所以先静音。想临时启用：把 `speechEnabled` 改为 `true`，`voice_server` 已有 `/speak`（默认走百度 `gettts`，失败回退有道/wget；设备上 Baidu HTTPS 会让 Zig TLS 握手失败，HTTP 可用）。音色/接口改进欢迎 PR。

### 为什么“语音”和“对话”都有？区别是什么？
- **语音**：在输入键盘里录音并把识别文字填入输入框/发送，回复只显示文字（普通聊天）。
- **对话**：全屏黑底小球，专门做连续语音对话；回复显示在球下方，原计划朗读并自动续听；当前静音、自动续听仍工作。适合专注说话、不想看键盘时。

### 为什么抓不到 100 张壁纸？图库只有 4 张？
仓库/Release 只带 4 张原创 starter（`starter-*.jpg`）。100 张 SomeACG 壁纸涉及第三方画师版权，**不随仓库分发**。运行 `python scripts/fetch_wallpapers.py`（需 `requests`、`Pillow`）抓取后推到设备，再进「工具箱 → 背景 → 进入图库」。抓取/裁切/展示问题见 [WALLPAPERS.md](WALLPAPERS.md)。

### 能直接放自己的图当壁纸吗？
可以：`adb push 你的图.jpg /userdata/f6app/wallpapers/`，然后进图库（自动刷新）或重启。建议横图；其它比例居中裁切。图库中点击即设为背景并返回。

### AI 为什么不再说“你是学生”？
用户要求不要把“是个学生”写进提示词。`ChatPage.qml` 的 `systemPrompt` 与 `VoiceOrb.qml` 的语音 prompt 都已去掉“学生/适合学生阅读”一类表述，默认是“运行在 F6 上的 AI 助手”。你可以自行改 prompt。

### 对话/拍照/语音需要联网吗？Key 要什么样的？
需要 WiFi。DeepSeek Key 来自 <https://platform.deepseek.com/>，只放设备 `/userdata/f6app/deepseek_key`。没有 Key：AI 会提示未配置；音乐/B 站的键盘搜索和播放不依赖 Key（但仍需网络与登录）。

### 拍照黑屏 / 点拍照没画面？
旧版 960×288 下预览管线缺少 `videoscale add-borders=true`，已修复。若仍无画面：确认 `/userdata/f6app/media_server` 在跑；看 `/tmp/camera_preview.log`；暗时点「补光」；镜头不要被遮住。抓拍后预览图是冻结的 JPEG，不是实时画面。

### 网易云/B 站登录失败？
- 先确认 WiFi 和系统时间；非官方接口/风控可能随时变化。
- 音乐页/B 站页右上角扫码登录；Cookie 过期就重新扫。
- 设备没有浏览器；二维码要用手机对应 App 扫。
- 如果接口失效，属于第三方变动，需要自行适配或等更新；见 README 的限制。

### 怎么退回原厂？
`sh install/uninstall.sh <serial>`；或手动删 `/userdata/app/scanpen`、`/userdata/app/debug.sh` 后重启。`--purge` 会删 `/userdata/f6app`（Key/Cookie/壁纸）。详见 [INSTALL.md](INSTALL.md)。

### 支持其它型号吗？
仅针对 D22NK130 / 960×288 适配和测试。其它 F6 固件/型号可能启动路径、显示尺寸、音频/相机设备、GStreamer 插件不同；需要自行移植，风险自担。

### 为什么仓库里没有固件/原厂二进制？
BBK 固件与 `/oem/scanpen` 是原厂版权文件；公开再分发不合适。`patches/` 只有脚本与配置；想用性能补丁，用 `patches/patch_scanpen.py` 处理**你自己导出**的 `/oem/scanpen`。`patches/README.md` 有步骤。

### 会突然播放音乐/声音吗？
生产启动器不会自动播放任何音乐。只有你主动播放网易云/B 站、主动开启 TTS 朗读，或运行会放音的测试脚本时才会出声。当前语音小球默认静音（`speechEnabled=false`），不会半夜突然朗读。

### 遇到 bug / 想贡献？
提 Issue，附：设备型号/固件、复现步骤、`/tmp/*.log` 相关片段（先打码 Key/Cookie/序列号）、截图（不要含二维码/Key）。欢迎 PR；见 [CONTRIBUTING.md](../CONTRIBUTING.md)。
