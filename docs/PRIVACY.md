# 隐私与安全

## 我们收集什么

**不收集。** 本项目没有服务器、没有遥测、没有统计、没有崩溃上报；所有界面与 helper 都运行在你的设备上，helper 只监听 `127.0.0.1`。

## 设备上保存的敏感数据

| 文件 | 内容 | 权限 | 说明 |
| --- | --- | --- | --- |
| `/userdata/f6app/deepseek_key` | DeepSeek API Key | 600 | 只用于向 `api.deepseek.com` 发请求（对话/ASR） |
| `/userdata/f6app/netease_cookies.txt` | 网易云登录 Cookie | 600 | 由扫码/导入产生；用于网易云接口 |
| `/userdata/f6app/bili_cookies.txt` | B 站登录 Cookie | 600 | 由扫码产生；用于 B 站接口 |
| `/userdata/f6app/cache/` | 相机抓拍/临时文件 | — | 可随时删除 |
| `/userdata/f6-agent-os-backup-*.tar` | 安装前备份 | 由 root 创建 | 可能含上述文件；不要发给别人 |
| 登录二维码截图 | 可能含会话 | — | 扫码登录时不要公开分享 |

仓库和 Release **不包含**这些文件；`.gitignore` 已排除。安装脚本不会上传任何东西到维护者；它只通过 ADB 操作你的设备。

## 数据会发往哪里

只有你在设备上使用对应功能时，设备才**直接**访问：

| 功能 | 目标 | 数据 |
| --- | --- | --- |
| AI 对话/拍照/扫题 | `api.deepseek.com` | 你的消息、图片 base64、系统提示词、最近 10 条上下文、API Key |
| 语音识别 | `api.deepseek.com`（ASR） | 录音 WAV |
| TTS（默认关闭） | 百度 `gettts` / 有道 `dictvoice` | 待朗读文本（仅在 `speechEnabled=true` 时） |
| 网易云音乐 | 网易云接口 | 搜索词、账号 Cookie、设备网络地址 |
| 哔哩哔哩 | B 站接口 | 搜索词、账号 Cookie |
| 获取可选壁纸 | SomeACG 镜像 `pic.elvish.me` / GitHub raw | 仅运行 `scripts/fetch_wallpapers.py` 时请求图片 |
| WiFi | 原厂 `wpa_supplicant.conf` | 由原厂配置管理 |

这些第三方服务的隐私政策/条款由它们各自负责，与本项目无关。

## 安全建议

- 不要把 `deepseek_key`、Cookie、`/userdata/f6-agent-os-backup-*.tar`、含二维码/Key 的截图上传到 GitHub/群聊。
- 不要把 API Key 写进 `ChatPage.qml`、`VoiceOrb.qml` 或任何会提交的文件；只放设备 `/userdata/f6app/deepseek_key`。
- 如果 Key 泄露：到 DeepSeek 控制台吊销/轮换，然后覆盖设备上的 `deepseek_key`。
- 如果 Cookie 泄露：在对应 App 退出登录/改密码，并删除设备上的 Cookie 文件。
- 不使用时，可删除 Key/Cookie，或运行 `install/uninstall.sh --purge`。
- 本设备改造涉及 root/ADB；请只在自己拥有的设备上操作，并注意 USB 调试安全。
- 从第三方 fork 安装时，请自行审查 QML/脚本/二进制；不要运行来路不明的 `install.sh`。

## 开源仓库的安全边界

- `.gitignore` 排除：`deepseek_key`、`netease_cookies.txt`、`bili_cookies.txt`、`cache/`、`ui_background`/`hide_media_pages`、`acg-*` 壁纸、备份/压缩包、日志。
- 代码中不硬编码 API Key、Cookie、账号或设备序列号；README/文档不含真实密钥或序列号。
- 如果你发现仓库中意外出现敏感信息，请立刻提 Issue（不要公开粘贴完整 Key/Cookie）。

## 第三方条款

- DeepSeek、网易云音乐、哔哩哔哩、百度/有道、SomeACG、Anthropic 等均与本项目无关联、未背书；使用即表示你同意各自条款。
- 非官方接口可能违反平台 ToS；请自行评估账号风险。
- 修改设备/原厂二进制可能违反保修或原厂条款；见 [PERFORMANCE.md](PERFORMANCE.md)。
- Claude 名称与标志是 Anthropic 的商标；本项目是 Claude 风格的第三方界面，不是 Anthropic 官方产品。

## 儿童/学生数据

本项目是通用工具，不针对儿童设计，也不在 AI prompt 中预设用户是学生。若你让未成年人使用 AI 功能，请自行确保符合当地法律与监护要求，并注意不要输入敏感个人信息。
