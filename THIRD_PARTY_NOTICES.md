# Third-party notices / 第三方组件与素材说明

F6 Agent OS 的原创代码与原创素材采用 MIT 许可（见 `LICENSE`）。下面列出仓库中使用/引用的第三方内容；它们各自遵循原许可，不在 MIT 范围内。

## 图标

- **Lucide Icons** — <https://lucide.dev/> · ISC License。  
  `f6app/icons/*.svg` 中的通用图标来自 Lucide；许可全文见 `f6app/icons/LICENSE-lucide.txt`。  
  仓库在此基础上生成了不同颜色（tone）的副本，以及少量项目自绘/改色图标。
- **Claude 标志** — 取自 [Simple Icons](https://simpleicons.org/) 的 `claude` 图标（Simple Icons 以 CC0 1.0 发布图标文件，但品牌名称与标志是其各自权利人的商标）。  
  `f6app/icons/claude-logo-*.svg` 是 Claude 星芒标志的改色副本。**Claude 与 Anthropic 是 Anthropic PBC 的商标**；本项目与 Anthropic 无关联、未获其背书。若你 fork 后公开发布，请自行评估商标使用；也可以把 `Chrome.qml`、`ChatPage.qml`、`ToolsPage.qml` 中的 `claude-logo` 换回普通图标。

## 字体

- 界面通过 `Theme.js` 指定 `OPPOSans` 字体族；字体文件**不随仓库分发**。若设备/系统没有该字体，Qt 会自动回退到系统字体，不影响运行。  
  字体版权归 OPPO / 原作者所有；如需在其它环境使用，请自行获取并遵守其许可。

## JavaScript / 二维码

- **qrcode-generator** (`f6app/qrcode.js`) — Copyright (c) 2009 Kazuhiko Arase，MIT License。  
  文件头保留了原版权与 MIT 声明；`QrCode.qml` 使用它绘制登录二维码。  
  "QR Code" 是 DENSO WAVE INCORPORATED 的注册商标。

## 壁纸

- `f6app/wallpapers/starter-*.jpg`：本项目用 `scripts/make_starter_wallpapers.py` 生成的抽象暖色底图，随 MIT 许可发布。
- `scripts/wallpapers.txt` 与 `scripts/fetch_wallpapers.py`：用于按清单从 SomeACG 的公开图源镜像获取约 100 张横屏插画（**图片本身不在仓库中，也不在 Release 包中**）。  
  来源：**SomeACG** <https://www.someacg.top/>，通过镜像 `edgeone-pic-api`（<https://github.com/Elvish064/edgeone-pic-api>，演示站 <https://pic.elvish.me/pc>）抓取；原作品来自 Pixiv。版权归各位画师/原作者所有；仅供个人、非商业的壁纸使用，请遵守 SomeACG 与 Pixiv 的条款，不要重新分发图片。详见 `docs/WALLPAPERS.md`。

## 拼音候选词库

- `f6app/pinyin_candidates.json` 是根据步步高词典笔 F6 设备上的 `/oem/pinyin_word.txt` 生成的拼音候选词映射（约 270 KB），用于自制屏幕键盘的中文输入。  
  该词表源于设备原厂数据，**不属于本项目原创内容**，可能受步步高/原权利人的权利约束；本项目仅出于让输入法可用的目的随应用附带，不对该数据主张版权或授予额外许可。  
  如果你要再分发/商用，请自行评估并替换为有合法许可的拼音词库；也可以从设备上重新生成。

## 服务与接口

本项目会访问以下第三方服务，相关使用受各自条款与隐私政策约束：

- **DeepSeek API** — 对话与语音识别（`https://api.deepseek.com`）；需要用户自己的 API Key。
- **网易云音乐** — 搜索、扫码登录、播放（非官方接口）；登录 Cookie 只保存于设备。
- **哔哩哔哩** — 搜索、UP 主、视频播放（非官方接口）；登录 Cookie 只保存于设备。
- **TTS** — `voice_server` 里保留 `/speak` 接口，使用百度 `gettts` / 有道 `dictvoice`（当前 `speechEnabled=false`，默认不朗读；见 docs/FAQ.md）。
- **SomeACG 图源镜像** — 仅由用户手动运行 `scripts/fetch_wallpapers.py` 时访问。

以上服务均与本项目无关联，也未对本项目背书。接口可能随时变化；若失效请提 Issue 或自行适配。

## 原厂固件与二进制

- 仓库**不包含**步步高 F6 的固件镜像、`/oem/scanpen`、任何修补后的 `scanpen_patched` 二进制。
- `patches/patch_scanpen.py` 只提供补丁脚本；你需要从**自己的设备**导出 `/oem/scanpen` 后自行补丁，并自行承担风险。
- `patches/logconfig_release.properities`、`patches/appConfig_original.ini` 是设备配置文本，仅作为可选性能设置参考；原厂配置版权归原厂所有。

## 构建/开发工具（不随包分发）

- **Zig 0.13**（构建 `media_server` / `voice_server`）— MIT License。
- **Python 3 / requests / Pillow**（仅运行 `scripts/*.py` 时需要）— 各自原许可。
- **Android platform-tools (adb)** — 用于安装；Apache 2.0 等。
