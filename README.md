# F6 Agent OS

> 把步步高词典笔 F6 变成一台 **Claude 风格的 AI 学习助手 / 迷你 Agent 终端**。  
> 960×288 触摸屏 · Qt 5.12 QML · 本地 Zig helper · 全离线界面 + 可选在线 AI/音乐/B 站。

[![Release](https://img.shields.io/github/v/release/B-bug985/f6-agent-os?label=release)](https://github.com/B-bug985/f6-agent-os/releases/latest)
[![License](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)
[![Platform](https://img.shields.io/badge/platform-BBK%20F6%20%2F%20D22NK130-6B8F71)](docs/INSTALL.md)

![F6 Agent OS 首页](docs/images/home.png)

> 说明：截图为 960×288 实机/离屏渲染；默认是暖纸白背景，可在「工具箱 → 背景」切换纯色或壁纸。

## 这是什么

F6 Agent OS 是为 **步步高词典笔 F6（D22NK130，RK3326S，Linux 4.4，960×288）** 写的一套替换启动器：

- 不刷机、不改只读 `/oem`；全部运行在 `/userdata`，随时可退回原厂 `scanpen`。
- 用 QML 写的 **Claude 暖色风格** 界面；960×288 紧凑布局，不是把 960×480 硬塞进小屏。
- 自带 AI 对话、拍照、扫题、语音输入、语音小球、网易云音乐、哔哩哔哩、工具箱、壁纸和音量控制。
- 两个静态 aarch64 Zig helper 负责联网/API/语音/相机/硬件视频层；前端不依赖浏览器/WebView。
- 所有密钥、Cookie 只放设备本地；仓库和 Release 都不包含。

## 功能

| 模块 | 内容 |
| --- | --- |
| **对话** | DeepSeek 文字对话（一次性返回，非流式）；多轮上下文最近 10 条；图片/拍照消息；Markdown 简单清理；聊天记录仅保存在运行内存 |
| **拍照 / 扫题** | 640×480 实时取景（硬件视频层）、补光 LED、冻结抓拍、发送到 AI；支持先输入文字再拍照 |
| **语音** | 点击开始、再点结束：录音 → DeepSeek ASR → 识别文字；也可从输入键盘进入 |
| **语音小球（对话）** | 全屏黑底 + Claude 星芒发光球（呼吸/聆听波纹/思考/说话/波形）；点小球开始/结束说话；AI 回复显示在球下方；**朗读默认关闭**（`speechEnabled=false`，音色待替换；见下文） |
| **网易云音乐** | 搜索、歌单列表、播放/暂停、音量、扫码登录、Cookie 仅存设备 |
| **哔哩哔哩** | 视频/UP 主搜索、UP 主空间、硬件视频层播放、暂停/停止、音量、扫码登录 |
| **工具箱** | 关于设备、重启、隐藏音乐/B 站入口、屏幕与触摸测试、背景设置 |
| **背景 / 壁纸** | 独立壁纸底层；6 个暖色纯色；每页 6 张的 3×2 图库；自定义图片目录；可选抓取 100 张 SomeACG 壁纸 |
| **音量** | 系统 MasterC/MasterP 0–100；`-`/`+` 与数字键盘输入 |
| **电源显示** | 按 `ac/online` + `usb/online` + `battery/current_now` 判断，不再被设备固定 `Charging` 状态误导 |
| **Claude 一致性** | 左上角、AI 头像、思考头像、关于设备卡片统一 Claude 星芒标志；模型名仍如实标注 DeepSeek |

### 截图

| 首页 | 语音小球 |
| --- | --- |
| ![首页](docs/images/home.png) | ![语音小球](docs/images/orb.png) |

| 聊天线程 | 关于设备 |
| --- | --- |
| ![聊天](docs/images/thread.png) | ![关于](docs/images/about.png) |

## 下载

**最新 Release：** <https://github.com/B-bug985/f6-agent-os/releases/latest>

| 文件 | 说明 |
| --- | --- |
| `F6-Agent-OS-v1.0.0.zip` | 可直接安装的完整包：应用 QML、helper 二进制、图标、4 张 starter 壁纸、安装脚本、文档 |
| `SHA256SUMS.txt` | 校验和 |

> 包内**不包含**：BBK 固件/原厂 `scanpen`/修补后的二进制、DeepSeek API Key、网易云/B 站 Cookie、SomeACG 100 张壁纸图片（版权原因，用脚本按需抓取）。

也可以直接 clone 仓库安装：

```sh
git clone https://github.com/B-bug985/f6-agent-os.git
cd f6-agent-os
sh install/install.sh <adb-serial>
```

## 快速开始

### 前置条件

1. 一台 **BBK 词典笔 F6 / D22NK130**（RK3326S，960×288）。其它型号/固件未验证，可能不兼容。
2. 设备已能通过 ADB 获得 **root shell**（能写 `/userdata`、`/userdata/app`）。本项目不包含开启 ADB 的漏洞利用；不同固件开启方式不同，请先自行确认 `adb shell id` 输出 `uid=0`。
3. 已配置好 WiFi（启动器会复用原厂的 `/data/cfg/wpa_supplicant.conf`）。
4. 电脑上有 `adb`（Android platform-tools）。
5. AI 功能需要你自己的 **DeepSeek API Key**（<https://platform.deepseek.com/>）。

> ⚠️ 改造有风险。请先备份自己的分区/原厂文件；本仓库不提供固件镜像，也不对变砖、数据丢失或账号风险负责。详情见 [docs/INSTALL.md](docs/INSTALL.md) 与 [docs/PRIVACY.md](docs/PRIVACY.md)。

### 安装

```sh
# 1. 解压 Release zip 或 clone 仓库后，在仓库根目录：
adb devices                         # 确认能看到你的设备

# 2. 安装（自动备份 → 推送 → 安装 boot wrapper/debug hook → 重启）
sh install/install.sh <adb-serial>

# 3. 想顺便写入 AI Key（可选；也可以装完后手动写）
DEEPSEEK_KEY='sk-你的key' sh install/install.sh <adb-serial>
```

重启后应进入 Claude 风格的 960×288 首页。首次使用建议按顺序试：

1. 点输入框 → 键盘输入 → 发送，确认 DeepSeek Key 正常；
2. 点「拍照」→ 看实时取景、补光、抓拍；
3. 点「对话」→ 黑底小球，对麦克风说话 → 再点小球发送；
4. 点「工具箱 → 背景」换纯色/壁纸；点「关于设备」确认电量不再误报充电。

更详细的步骤、备份、排错、卸载见 [docs/INSTALL.md](docs/INSTALL.md)。

### 配置 DeepSeek API Key

Key 只保存在设备上的 `/userdata/f6app/deepseek_key`（权限 600），不会进入仓库、Release 或日志：

```sh
adb shell 'umask 077; printf %s "sk-你的key" > /userdata/f6app/deepseek_key; chmod 600 /userdata/f6app/deepseek_key'
```

也可以在安装时通过环境变量 `DEEPSEEK_KEY` 传入（见上）。

### 恢复原厂

```sh
sh install/uninstall.sh <adb-serial>           # 移除启动器与 hook，保留 /userdata/f6app 数据
sh install/uninstall.sh --purge <adb-serial>   # 连同 Key、Cookie、壁纸一起删除
```

卸载后重启，原厂会从 `/oem/scanpen` 启动。安装脚本会在 `/userdata/f6-agent-os-backup-*.tar` 留一份备份。

## 使用说明

- **切换页面**：左侧栏「对话 / 音乐 / B站 / 工具 / 词典」；「词典」会退出启动器进入原版 `scanpen`。
- **隐藏音乐/B 站**：工具箱 → 关于设备 → 「隐藏音乐和 B 站」，重启后生效；恢复同理。设置保存在 `/userdata/f6app/hide_media_pages`。
- **背景**：工具箱 → 背景。能选 6 个纯色；点「进入图库 · N 张」进入独立图库层（3×2/页，点一张立即设为背景）；自定义图片放 `/userdata/f6app/wallpapers/` 后自动出现。背景是一个独立底层，四个页面透明叠在上面。
- **壁纸**：仓库只带 `starter-01..04`（原创抽象暖色）。想要 100 张 SomeACG 二次元横屏，运行：
  ```sh
  pip install requests Pillow
  python scripts/fetch_wallpapers.py
  adb push f6app/wallpapers/. /userdata/f6app/wallpapers/
  ```
  详见 [docs/WALLPAPERS.md](docs/WALLPAPERS.md)。
- **语音小球**：首页/线程输入框的「对话」。进入即开始听，再点小球结束录音并发送；AI 回复显示在球下方。**朗读默认关闭**，不会半夜突然出声；想启用可把 `VoiceOrb.qml` 的 `speechEnabled` 改为 `true`（音色/接口见 [docs/FAQ.md](docs/FAQ.md)）。
- **网易云/B 站登录**：页面右上角扫码/退出；Cookie 只保存在设备 `/userdata/f6app/netease_cookies.txt`、`bili_cookies.txt`；不进仓库/Release。
- **重启**：工具箱 → 关于设备 → 「重启设备」（两步确认）。

## 目录结构

```text
f6-agent-os/
├─ f6app/                    # 推送到设备 /userdata/f6app 的全部应用文件
│  ├─ launcher.qml           # AgentShell：壁纸底层 + 四页 + 页面切换
│  ├─ Chrome.qml             # 64px 侧栏 + 40px 顶栏（含 Claude 标识）
│  ├─ ChatPage.qml           # 首页/聊天/拍照/扫题/语音小球入口
│  ├─ VoiceOrb.qml           # 全屏黑底语音小球层（z=600）
│  ├─ MusicPage.qml / BilibiliPage.qml / ToolsPage.qml
│  ├─ InputSheet.qml / KeyButton.qml / ScanOverlay.qml
│  ├─ VolumeControl.qml / VolumeKeypad.qml / QrLoginOverlay.qml / QrCode.qml / qrcode.js
│  ├─ WallpaperBackground.qml / Theme.js / AppIcon.qml / AppButton.qml
│  ├─ icons/                 # Lucide 图标 + Claude 星芒改色副本
│  ├─ wallpapers/            # starter-01..04 + CREDITS.txt
│  ├─ media_server(.zig)     # 端口 8766：音乐/B站/相机/音量/壁纸/背景
│  ├─ voice_server(.zig)     # 端口 8765：录音/ASR/TTS/音频路由
│  ├─ net_up.sh              # 启动器模式拉起 WiFi
│  └─ scanpen_wrapper.sh     # boot wrapper 源文件（install/scanpen 同步）
├─ install/                  # install.sh / uninstall.sh / scanpen / debug.sh
├─ docs/                     # 安装、架构、开发、自定义、壁纸、隐私、FAQ、致谢
├─ patches/                  # 可选性能补丁脚本与配置（不含原厂二进制）
├─ scripts/                  # 壁纸抓取/生成、清单
├─ LICENSE / THIRD_PARTY_NOTICES.md / CHANGELOG.md
└─ README.md
```

## 架构一瞥

```text
                    ┌──────────────────────────────┐
 触摸 / 硬件按键 →  │ qmlscene launcher.qml (960×288)│
                    │  WallpaperBackground (底层)    │
                    │  Chat/Music/Bilibili/Tools     │
                    │  Chrome + InputSheet + overlays│
                    │  VoiceOrb (z=600)              │
                    └───────┬───────────────┬────────┘
                            │ XHR            │ XHR
                    ┌───────▼──────┐  ┌──────▼─────────┐
                    │ voice_server │  │ media_server   │
                    │ :8765        │  │ :8766          │
                    │ 录音/ASR/TTS │  │ 网易云/B站/相机 │
                    │ 音频路由     │  │ 音量/壁纸/背景  │
                    └───────┬──────┘  └──────┬─────────┘
                            │                 │
                    DeepSeek API / TTS   NetEase / Bilibili / gst / V4L2 / DRM
```

- 启动：`/userdata/app/scanpen`（wrapper）拉起 `net_up.sh`、两个 helper、`qmlscene launcher.qml`；退出/崩溃/点词典时清理 helper、音频、相机灯并 `exec /oem/scanpen`。
- 界面：四页共用 `Chrome` 和唯一 `WallpaperBackground` 底层；页面本身透明。覆盖层：InputSheet z=100，ScanOverlay z=500，VoiceOrb z=600；背景面板 z≈431，图库 z=440。
- helper：Zig 静态 aarch64 二进制，监听 `127.0.0.1`，无外部监听端口。
- 详细数据流、端点、文件职责与安全边界见 [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md)。

## 已知限制与待办

- **仅适配 F6 / D22NK130 的 960×288 屏幕**。960×480 全屏实验因超出屏幕/更卡已放弃；其它分辨率未适配。
- **GPU 加速未启用**：仍为 QML 软件渲染；没有切 Weston。GPU governor 在原厂调试钩子里设为 performance。
- **语音小球朗读默认关闭**：现有百度/有道 TTS 音色不满意；`VoiceOrb.speechEnabled=false`。计划换成 DeepSeek 手机端同款音色（需要确认其 TTS 接口/条款），在此之前只显示文字、不发声。
- **语音识别**：依赖设备麦克风与 DeepSeek ASR；没有自动静音检测（VAD），需要再点一下小球结束录音；嘈杂环境识别率有限。
- **AI 回答不流式**；超长回答会减少朗读/换行显示；上下文只保留最近 10 条、仅内存。
- **网易云/B 站为非官方接口**，随时可能因风控/改版失效；播放依赖设备自带的 GStreamer/硬件解码/DRM 视频层。
- **未在所有固件版本上验证**；`patches/patch_scanpen.py` 只匹配 D22NK130 测试版本。
- 手机端远程控制、固件 OTA、TTS 音色切换、多语言界面等未实现。

## 文档

- [安装 / 备份 / 排错 / 卸载](docs/INSTALL.md)
- [架构与数据流](docs/ARCHITECTURE.md)
- [开发与构建](docs/DEVELOPMENT.md)
- [自定义（Key、背景、隐藏入口、语音开关）](docs/CUSTOMIZE.md)
- [壁纸与版权](docs/WALLPAPERS.md)
- [可选性能补丁](docs/PERFORMANCE.md)
- [隐私与安全](docs/PRIVACY.md)
- [常见问题](docs/FAQ.md)
- [致谢与来源](docs/CREDITS.md)
- [更新日志](CHANGELOG.md)
- [第三方组件声明](THIRD_PARTY_NOTICES.md)

## 致谢与来源

- **Claude / Anthropic**：配色与视觉灵感；Claude 星芒标志来自 Simple Icons（品牌与标志归 Anthropic 所有）。本项目与 Anthropic 无关联。
- **Lucide Icons**（ISC）：界面图标。
- **qrcode-generator**（MIT，Kazuhiko Arase）：二维码渲染。
- **SomeACG**（<https://www.someacg.top/>）与 `edgeone-pic-api`：可选 100 张壁纸图源；图片不随仓库分发，版权归原作者。
- **DeepSeek**：对话与语音识别 API；**网易云音乐** / **哔哩哔哩**：内容与账号服务；**百度/有道**：TTS 接口（默认关闭）。
- **Zig**、**Qt 5.12 QML / qmlscene**、**GStreamer**、**Rockchip** 等开源与设备组件。
- 感谢所有在实机上帮忙测试、提意见的人。

## 免责声明

- 本项目是个人兴趣改造，**与步步高/BBK、Anthropic、DeepSeek、网易云音乐、哔哩哔哩、SomeACG 均无关联**，也未获其授权或背书。
- 不包含 BBK 固件、`/oem` 二进制、修补后的原厂 `scanpen`、账号 Cookie 或 API Key；使用者需自行准备设备、ADB/root、API Key 和网络，并遵守当地法律及各服务条款。
- 修改设备、使用非官方接口、抓取第三方图片和修改原厂二进制均有风险；作者不对设备损坏、账号封禁、数据丢失或版权纠纷负责。请自行备份、自担风险。
- 若你是权利人并认为某处内容不当，请提 Issue，我们会尽快处理。

## License

本项目原创代码与素材采用 [MIT License](LICENSE)。第三方组件/素材见 [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md)。  
欢迎 Issue、PR、Fork；如果这个项目帮到了你，点个 Star ⭐ 就是最好的支持。
