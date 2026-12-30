# 架构与数据流

## 1. 运行环境

| 项 | 值 |
| --- | --- |
| 设备 | BBK 词典笔 F6 / D22NK130 |
| SoC | Rockchip RK3326S（4×Cortex-A35 + Mali-G31） |
| 内核 | Linux 4.4.189 aarch64 |
| 显示 | 480×960 物理面板，逻辑 960×288（旋转 270°） |
| 图形 | 当前 UI 用 `qmlscene` + Qt 5.12 `linuxfb` 软件渲染；硬件视频层走 DRM/KMS |
| 图形内存 | `/dev/fb0` 480×960；QPA 参数 `linuxfb:fb=/dev/fb0:size=480x960:mmSize=480x960:offset=0x0:tty=/dev/ttyS4:rotation=270:rect=0,0,480,960` |
| 前端 | QML/QtQuick 2.12，`QV4_FORCE_INTERPRETER=1` |
| 后端 | 两个静态 aarch64 Zig 0.13 二进制，仅监听 `127.0.0.1` |
| 启动 | `/userdata` 上的 wrapper + 原厂 `/oem/scanpen` 回退 |

逻辑坐标 `(x,y,w,h)` 与物理屏幕的映射（rotation=270, offset=0）：

```text
physical_x = logical_y
physical_y = 960 - (logical_x + logical_w)
physical_w = logical_h
physical_h = logical_w
```

所以 960×288 的逻辑画面正好覆盖 480×960 的物理面板。不要把根 QML 改成 960×480（会超出屏幕，且软件渲染更卡；这是已验证放弃的方案）。

## 2. 启动链

```text
原厂 init / S96setup_scanPen.sh
   ├─ source /userdata/app/debug.sh
   │    ├─ 打开 MTP+ADB（/tmp/.usb_config）
   │    ├─ 可选 bind logconfig / appConfig
   │    ├─ CPU/DMC/GPU governor = performance
   │    └─ 若 /userdata/f6app/scanpen_patched 存在 → bind 到 /oem/scanpen
   └─ 执行 /userdata/app/scanpen
        ├─ 有 /userdata/app/skip_launcher → exec /oem/scanpen
        ├─ 有 /userdata/app/run_test_once → 跑一次 boot_test.qml
        ├─ 后台: net_up.sh
        ├─ 后台: voice_server  (:8765)
        ├─ 后台: media_server  (:8766)
        ├─ 前台: qmlscene launcher.qml
        ├─ 退出后写 /userdata/f6apptest.log
        ├─ 清理 helpers、gst、arecord、相机灯、麦克风/扬声器路由
        └─ rc=62 重启 / rc=63 关机 / 其它 → exec /oem/scanpen
```

`wrapper` 在 `install/scanpen`，安装时复制到 `/userdata/app/scanpen`。它不修改 `/oem`；原厂启动器和固件保持只读。

`debug.sh` 的职责是让启动器模式下 ADB 也可用、设置性能 governor、以及可选的日志/二进制覆盖。`/userdata/f6app/no_adb` 可关闭 ADB 自动配置。

## 3. UI 层

```text
launcher.qml (AgentShell, 960×288)
├─ WallpaperBackground         z=0    唯一壁纸底层（纯色或 image:...）
├─ ChatPage                   页 0   首页 / 线程 / 输入 / 拍照 / 语音小球
│   ├─ Chrome                 z=10   左侧 64px 栏 + 顶部 40px 栏
│   ├─ InputSheet             z=100  960×288 全屏键盘（拼音/英文/语音/ASR）
│   ├─ ScanOverlay            z=500  拍照/扫题取景层
│   └─ VoiceOrb               z=600  黑底语音小球层
├─ MusicPage                  页 1   网易云
├─ BilibiliPage               页 2   B 站
└─ ToolsPage                  页 3   工具箱
    ├─ About overlay          z=400
    ├─ Background panel       z≈431（纯色 + 当前壁纸 + 图库入口）
    ├─ Wallpaper gallery      z=440（3×2/页，6 张/页）
    └─ Screen test            z=450
```

- **单壁纸层**：四页本身透明，不各自画背景；`WallpaperBackground` 只在 `AgentShell` 里实例化一次。这样切换页面/打开面板都不用重载壁纸，也避免每页重复图片解码。
- **Chrome**：左侧 64px 栏（Claude 星芒、对话/音乐/B站/工具/词典、在线状态）+ 顶部 40px 栏（标题、模型、新对话、拍照/扫题、WiFi/电量/时间）。隐藏音乐/B 站时，侧栏和页面导航都会跳过 1/2 页。
- **状态归属**：`ChatPage` 拥有聊天 `ListModel`、`apiMessages`、`busy`、当前请求 XHR 与串行号；`VoiceOrb` 只是语音 I/O + 动画层。
  - 文字输入：`ChatPage.openInput()` → `InputSheet` → `onSubmitted` → `sendQuestionText()`。
  - 对话小球：`ChatPage.openVoiceOrb()` → `VoiceOrb.open()`（直接调用，不依赖父子信号转发）；`VoiceOrb` 完成 ASR → 自己调 DeepSeek → 显示文字/可选 TTS → 通过 `turnCompleted(userText, aiText)` 把本轮追加进聊天记录。
  - 这样即使 `AgentShell` 被 `Loader`/其它容器加载，点击也能直接打开小球。
- **覆盖层级**：背景面板/图库只覆盖除 Chrome 之外的内容；`VoiceOrb` 是最上层，隐藏所有页面内容。
- **背景持久化**：`/userdata/f6app/ui_background`，格式 `color:#RRGGBB` 或 `image:/userdata/f6app/wallpapers/xxx.jpg`。`AgentShell` 启动时读取；`ToolsPage` 通过 `media_server` 的 `/launcher/background` 写入。
  - 图库/面板图片列表来自 `/launcher/wallpapers`（扫描 `wallpapers/` 下的 jpg/jpeg/png）。
  - 图片上叠 42% 暖纸白薄纱，保证文字可读；纯色不加薄纱。

### 3.1 Chromium / 布局要点

- 根 QML 固定 960×288；内容区 `x=64..960, y=40..288`。
- 首页只保留问候语 + 输入框（拍照/扫题/语音/对话 + 发送），没有快捷问题和能力卡片。
- 工具箱 3 张卡：关于设备 / 屏幕与触摸 / 背景与壁纸。
- 字体为 `OPPOSans`，缺失时回退系统字体；`font.pixelSize` 必须为整数（Qt 5.12）。
- 图标是 `AppIcon` 加载 `icons/<name>-<tone>.svg`；Claude 星芒使用 `claude-logo` 的 `claude/claudeDark/white/ink` 变体。

## 4. 语音小球（VoiceOrb）

状态机：`idle → listening → thinking → speaking → listening …`（`error` 可重试）。

```text
open()
  └─ GET :8765/start        开始录音（arecord 16k/mono/30s 上限）
       └─ 用户点小球 / 30s 超时
            └─ GET :8765/stop   结束录音 → DeepSeek ASR → text
                 └─ POST api.deepseek.com/chat/completions（独立简洁语音 prompt）
                      ├─ 有文字：显示在球下方
                      ├─ speechEnabled=true → GET :8765/speak?text=... → 轮询 /speak/status → 播完自动再听
                      └─ speechEnabled=false → 显示文字 → 延时后自动再听（当前默认）
```

- **默认静音**：`VoiceOrb.qml` 的 `speechEnabled: false`。这样即使误触，也不会突然朗读/半夜出声。要启用改这一行。
- **打断**：`speaking` 时点小球 → `/speak/stop` → 延时重新开始听；`thinking` 时点小球会取消当前串行并重听；`listening` 时点小球 = 结束并发送。
- **TTS 接口**（`voice_server`）：
  - `GET /speak?text=<urlencoded>`：合成并**异步**播放（先尝试直连，失败后走 `wget` 抓取；MP3 头校验），立即返回；播放进程由 helper 管理。
  - `GET /speak/status`：`{ok,playing}`；QML 每 400ms 轮询。
  - `GET /speak/stop`：终止播放并清理临时文件。
  - 音色/来源：当前 `voice_server.zig` 保留百度 `gettts` + 有道 `dictvoice` 回退；这是**临时音色**，用户反馈不好听，计划换 DeepSeek 手机端同款朗读；未完成前保持静音。
- **`/start` 会先停掉正在播放的 TTS**，避免把助手自己的声音录进去。
- 录音失败/为空：显示提示并自动重新聆听；AI 请求失败：显示错误文字，点小球可重试。
- 注意：真实硬件上的自动续听/打断/音质仍需要在设备上实测；仓库中的判断均通过离屏 QML + 本地 helper 验证。

## 5. helper 与端点

两个 helper 都只绑定 `127.0.0.1`，不需要外部端口。前端用 `XMLHttpRequest` 调本地 HTTP。

### voice_server (`:8765`)

| 端点 | 作用 |
| --- | --- |
| `/start`, `/stop`, `/cancel`, `/status` | 录音（arecord）/停止并把 WAV 发给 DeepSeek ASR/取消/状态 |
| `/ping` | 健康检查 |
| `/audio/on`, `/audio/off` | `amixer` 设置 `Playback Path SPK/OFF`、TFA Profile、TFA Stop |
| `/speak`, `/speak/stop`, `/speak/status` | 异步 TTS 播放/打断/状态（默认不触发） |

### media_server (`:8766`)

| 分类 | 说明 |
| --- | --- |
| `/netease/*` | 搜索、歌曲 URL、二维码登录（chainId/poll）、Cookie 导入/登出、`/me` |
| `/bili/*` | 视频/UP 主搜索、UP 主投稿、视频流地址、播放/暂停/继续/停止、扫码登录、`/me` |
| `/camera/*` | `preview/start?rect=...`、`preview/stop`、`capture`、`light?on=0/1`；`/dev/video0` + GStreamer + 硬件视频层；补光 LED `/sys/class/leds/camera-led/brightness` 0/128 |
| `/audio/volume?value=0..100` | 读写系统音量（`MasterC`/`MasterP`） |
| `/launcher/hide_media?value=0/1` | 隐藏音乐/B 站入口，写 `/userdata/f6app/hide_media_pages` |
| `/launcher/background?value=...` | 写 `/userdata/f6app/ui_background`（`color:#...` 或 `image:/userdata/f6app/wallpapers/...`） |
| `/launcher/wallpapers` | 列出 `wallpapers/` 下图片路径 |

### 硬件视频层 rect

- 相机预览（`ScanOverlay`，逻辑区域 `(0,0,512,288)`）：`rect=96,448,288,512`，win0 dst 居中（如 `96x493, 288x422`）。
- B 站播放（逻辑 `(72,46,426,240)`）：`rect=142,462,240,426`。
- 计算依据是第 1 节的坐标映射；改布局后要同步改这些 rect，否则硬件画面会错位。`media_server` 对 rect 有校验，非法值会回退默认。

### 音频路由

- `voice_server` 的 `/audio/on` 设置 `Playback Path SPK`、`TFA Profile music`、`TFA Stop off`；`/audio/off` 置 `Playback Path OFF`。
- 录音前 `Capture MIC Path Main Mic`；结束后 `MIC OFF`。
- wrapper 退出时统一清理：停止 helper/gst/arecord、关相机 LED、关麦克风、`Playback Path OFF`。

### 相机预览管线（踩过的坑）

GStreamer 必须包含 `videoscale add-borders=true` 后再接 `kmssink`：

```text
v4l2src device=/dev/video0 ! video/x-raw,NV12,640x480 ! videoconvert !
videoflip method=counterclockwise ! videoscale add-borders=true !
video/x-raw,NV12,width=288,height=512 ! kmssink render-rectangle='<96,493,288,422>'
```

没有 `videoscale` 时 `videoflip` 的 640×480 输出与 288×512 的 sink caps 无法协商，表现为“点拍照没画面”。抓拍固定多抓帧并保存 640×480 JPEG。

## 6. 电池显示

设备 `battery/status` 在拔掉电源后仍会报 `Charging`/`Full`。`Chrome.qml` 与 `ToolsPage.qml` 统一改为：

```js
acOnline  = readText("/sys/class/power_supply/ac/online") === "1";
usbOnline = readText("/sys/class/power_supply/usb/online") === "1";
cur       = parseInt(readText("/sys/class/power_supply/battery/current_now"), 10);
charging  = acOnline || (usbOnline && !isNaN(cur) && cur > 250000);
```

在测试设备上：插电脑 USB 时 `ac=0, usb=1, cur≈71–151 mA` → 显示「使用中」；墙充 `ac=1` → 显示「充电中」；全拔掉 `ac=0, usb=0` → 「使用中」。如果你设备的墙充只走 `usb/online` 且电流低于阈值，可能会误显示「使用中」；可调整 `250000` 阈值。当前 UI 不在顶栏写“充电中”文字，只在「关于设备」里显示充电/使用中。

## 7. 存储与配置

| 路径 | 说明 |
| --- | --- |
| `/userdata/app/scanpen` | 启动 wrapper（安装时替换；删除即回原厂） |
| `/userdata/app/debug.sh` | 原厂 init source 的 debug hook |
| `/userdata/app/skip_launcher` | 存在即直接进原厂 |
| `/userdata/app/run_test_once` | 存在则开机跑一次 `boot_test.qml`（诊断用） |
| `/userdata/f6app/` | 应用、helper、图标、壁纸、Key、Cookie、配置 |
| `/userdata/f6app/deepseek_key` | API Key（600；不进仓库/Release） |
| `/userdata/f6app/netease_cookies.txt`, `bili_cookies.txt` | 登录 Cookie（600；不进仓库/Release） |
| `/userdata/f6app/ui_background` | 当前背景 spec |
| `/userdata/f6app/hide_media_pages` | `1` = 隐藏音乐/B 站 |
| `/userdata/f6app/wallpapers/` | 壁纸图片（starter + 可选 acg + 自定义） |
| `/userdata/f6apptest.log` | 启动器退出码/时间 |
| `/tmp/voice_server.log`, `/tmp/media_server.log` | helper 日志 |
| `/tmp/net_up.log` | WiFi 拉起日志 |

## 8. 安全边界

- 仓库/Release 明确排除：`deepseek_key`、`netease_cookies.txt`、`bili_cookies.txt`、`/userdata/f6-agent-os-backup-*.tar`、缓存、设备序列号/局域网 IP、固件镜像、原厂二进制。
- helper 只监听回环地址，不做端口转发；没有遥测。
- 所有第三方请求由设备直接发起（DeepSeek、网易云、B 站、TTS、SomeACG 脚本）；没有中间服务器。
- 主要风险来自第三方服务条款、设备改造本身、以及用户自己泄露 Key/Cookie；详见 [PRIVACY.md](PRIVACY.md)。
