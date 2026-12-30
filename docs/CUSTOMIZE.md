# 自定义

## 1. DeepSeek API Key

- 设备路径：`/userdata/f6app/deepseek_key`（权限 600）。
- 安装时：`DEEPSEEK_KEY='sk-...' sh install/install.sh <serial>`。
- 安装后：

```sh
adb shell 'umask 077; printf %s "sk-你的key" > /userdata/f6app/deepseek_key; chmod 600 /userdata/f6app/deepseek_key'
```

- 删除即停用 AI：`adb shell rm -f /userdata/f6app/deepseek_key`。音乐/B 站的键盘搜索和播放不依赖它。
- 模型/参数在 `ChatPage.qml` 的 `systemPrompt` 与请求 JSON 里：`model: "deepseek-flash"`、`max_tokens: 2048`；语音小球在 `VoiceOrb.qml` 的 `askAI()` 里用独立 prompt 和 `max_tokens: 512`。
- **提示词不预设用户身份**：默认 `systemPrompt` 是“运行在步步高词典笔 F6 上的 AI 助手”，不再写“学生/适合学生阅读”。想改人设/语气，直接改 `ChatPage.qml` 顶部的 `systemPrompt` 和 `VoiceOrb.qml` 里 `askAI()` 的 system 消息。

## 2. 背景与壁纸

| 操作 | 位置 |
| --- | --- |
| 纯色（6 个） | 工具箱 → 背景 → 纯色 |
| 更改/查看壁纸 | 工具箱 → 背景 → 当前预览 / 「进入图库 · N 张」 |
| 图库 | 每页 6 张（3×2），‹ 1/N › 翻页；点一张设为背景并返回 |
| 自定义图片 | `adb push 图.jpg /userdata/f6app/wallpapers/`，打开图库会自动刷新 |
| 100 张 SomeACG | 运行 `python scripts/fetch_wallpapers.py` 后推到设备（见 WALLPAPERS.md） |
| 恢复默认暖纸白 | 在「背景」里点「暖纸白」 |

持久化文件 `/userdata/f6app/ui_background`：

```text
color:#F7F6F1
image:/userdata/f6app/wallpapers/acg-016-93139241_p0.jpg
```

要直接改：

```sh
adb shell 'echo "color:#EEF4ED" > /userdata/f6app/ui_background; reboot'
```

壁纸会叠 42% 暖纸白薄纱（`WallpaperBackground.qml`）；如果某张图太花导致文字难读，可改这个 opacity，或换图。

## 3. 隐藏音乐 / B 站入口

- 工具箱 → 关于设备 → 「隐藏音乐和 B 站」。设置写到 `/userdata/f6app/hide_media_pages`（`1` 隐藏，`0` 显示）。
- 隐藏后侧栏不显示音乐/B站，导航也会跳过 1/2 页；重新点按钮可恢复。
- 想彻底移除，可删 `MusicPage.qml`/`BilibiliPage.qml` 并从 `launcher.qml` 去掉对应页面；隐藏开关不影响文件。

## 4. 语音小球与 TTS

- `VoiceOrb.qml` 顶部 `property bool speechEnabled: false`：当前默认**不朗读**；改成 `true` 会调用 `voice_server` 的 `/speak` 并播放。
- 目前 `/speak` 的临时音色来自百度/有道（用户反馈不好听）；计划换 DeepSeek 手机端同款朗读，尚未接入。详见 FAQ。
- 最长录音 30 秒；`VoiceOrb.qml` 的 `voiceTimer` 到 30 秒自动结束并发送。
- 想改小球外观：`VoiceOrb.qml` 的 `orbWrap`/`orbBody` 渐变、`ripple1/2`、`waveRow`，以及 `icons/claude-logo-*.svg`。
- 想改状态文案：搜索 `setState("listening"` / `setState("speaking"` 等。

## 5. 拍照 / 扫题

- `ScanOverlay.qml`：左 512×288 取景、右 448 面板；拍照、重拍、补光、发给 AI、取消。
- 硬件预览 rect 在 `startPreview()`：`/camera/preview/start?rect=96,448,288,512`；抓拍 `/camera/capture`。
- 补光 LED 路径 `/sys/class/leds/camera-led/brightness`（0/128）；关闭浮层会关灯。
- 相机/窗口坐标改变时需同时改 rect，参考 `docs/ARCHITECTURE.md` 第 1 节。

## 6. 音量

- 系统音量 0–100；`VolumeControl.qml`（`-`/`+`、百分比），点百分比打开 `VolumeKeypad.qml`。
- 默认系统音量由设备 `MasterC`/`MasterP` 控制；B 站 GStreamer 内部增益为 100%。

## 7. 键盘与输入

- `InputSheet.qml` 960×288 全屏键盘：拼音/英文/数字符号、候选、语音（`/start`/`/stop`）、ASR、发送。
- 拼音词库 `pinyin_candidates.json` 来自原厂词表（见 THIRD_PARTY_NOTICES.md）；想换词库需生成同结构 JSON（`pinyin -> [candidates]`），或直接改 `InputSheet.qml` 的加载路径。
- 首页/线程的输入框是 `ChatPage.qml` 的 `Rectangle` + `InputSheet`；改按钮时注意同时改首页和线程两处。

## 8. 字体与配色

- `Theme.js`：Claude 暖色 token（`bg #F7F6F1`、`accent #D97757`、`rail #F1EFE9` 等）。
- `Theme.font` 默认 `OPPOSans`；没有该字体时回退系统字体。
- 改色后检查：卡片边框、输入键盘、图库、关于页、音量键盘、二维码浮层是否仍可读。

## 9. 启动与性能

- 隐藏音乐/B 站、切换壁纸、修改模型/提示词都不需要重编译。
- 启动 wrapper `install/scanpen` 可改 helper 启动、退出码（62 重启 / 63 关机）。
- 性能补丁（可选）见 `patches/README.md`；不装补丁也能运行启动器。

## 10. 重新抓壁纸 / 调整清单

- 清单：`scripts/wallpapers.txt`（每行一个 SomeACG 镜像文件名）。
- 换/加图：往清单追加文件名，或直接把裁好的 960×288 图片放进 `f6app/wallpapers/`。
- 重新生成 starter：`python scripts/make_starter_wallpapers.py`。
