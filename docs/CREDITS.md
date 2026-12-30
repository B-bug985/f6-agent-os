# 致谢与来源

F6 Agent OS 是一个个人兴趣项目，站在很多公开资料、开源组件和设备社区经验之上。

## 视觉与素材

- **Claude / Anthropic**：Claude 暖色系配色、星芒标志与 Agent 交互灵感。Claude 星芒图标取自 [Simple Icons](https://simpleicons.org/)（CC0 图标文件）；Claude 名称与标志是 Anthropic 的商标。本项目与 Anthropic 无关联、未获授权/背书。
- **Lucide Icons**（<https://lucide.dev/>，ISC）：界面通用图标；许可见 `f6app/icons/LICENSE-lucide.txt`。
- **SomeACG**（<https://www.someacg.top/>）：可选的 100 张横屏壁纸来源；通过公开镜像 `edgeone-pic-api`（<https://github.com/Elvish064/edgeone-pic-api>，<https://pic.elvish.me/pc>）获取。图片不随仓库/Release 分发；版权归原作者/画师；映射与原始文件名见 [WALLPAPERS.md](WALLPAPERS.md)。
- **OPPOSans**：界面字体族（字体文件不随仓库分发；缺失时回退系统字体）。

## 开源组件

- **Qt 5.12 / QtQuick / qmlscene**：设备端 UI 运行时（LGPL/GPL 等，按 Qt 许可）。
- **Zig 0.13**：`media_server` / `voice_server` 的交叉编译工具链（MIT）。
- **qrcode-generator**（Kazuhiko Arase，MIT）：`f6app/qrcode.js`；文件头保留原声明。
- **GStreamer / Rockchip MPP / V4L2 / ALSA**：设备端相机预览、硬件视频层与音频。
- 其它第三方声明见 [THIRD_PARTY_NOTICES.md](../THIRD_PARTY_NOTICES.md)。

## 服务

- **DeepSeek**：对话与语音识别 API（需要用户自己的 Key）。
- **网易云音乐**、**哔哩哔哩**：内容/账号/播放（非官方接口；Cookie 只存设备）。
- **百度 TTS / 有道 dictvoice**：`voice_server` 中保留的临时朗读来源（默认关闭）。
- **SomeACG 图源镜像**：可选壁纸抓取。

## 设备与思路

- 感谢 BBK 词典笔 F6 社区/逆向资料对分区、原厂 `scanpen`、RK3326S 显示/音频/DRM 的探索；本项目的性能补丁思路（monkey 巡检、隐藏 QML 动画、日志级别）来自对原厂行为的观察与实测。
- 感谢在实机上帮忙试用、反馈 UI/壁纸/语音问题和提出建议的每一位朋友。

## 本项目的原创部分

除特别注明外，`f6app/` 下的 QML、Zig helper、安装/抓取/补丁脚本、文档、4 张 starter 壁纸与截图由本项目维护者编写/生成，采用 MIT 许可（见 `LICENSE`）。部分设备端适配参数（显示旋转/音频设备/相机管线/原厂接口路径）来自对设备的分析，仅用于互操作与个人改造。

## 贡献者

- **B-bug985** — 项目发起、实机改造、界面与功能实现、文档。
- 欢迎通过 Issue/PR 加入；你的名字可以出现在这里。

> 若你是权利人，认为某处素材/代码使用不当，请提 Issue，我们会核实并尽快调整或移除。
