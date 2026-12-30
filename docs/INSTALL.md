# 安装、备份、卸载与排错

本文面向 **BBK 词典笔 F6（D22NK130 / RK3326S / 960×288）**。不同固件/型号可能路径或行为不同；请先确认你的设备能通过 ADB 获得 root shell。

> ⚠️ 所有操作都有风险。修改 `/userdata`、替换 boot wrapper、绑定原厂二进制都可能让设备无法正常启动或丢失数据。**先备份**，并确保你能通过原厂恢复方式（或已有分区镜像）救回设备。作者不对变砖/数据丢失负责。

## 1. 前置条件

- 设备已开启 ADB，且 `adb shell id` 显示 `uid=0`（root）。
  - 本项目不包含开启 ADB 的漏洞利用；不同固件版本方法不同，请自行确认。
  - 本项目在 `adb shell` 为 root、`/userdata` 可写的 D22NK130 上开发和验证。
- 设备已连接过 WiFi（启动器复用原厂 `/data/cfg/wpa_supplicant.conf`）。
  - 没有可用 WiFi 时，AI / 音乐 / B 站 / 在线 TTS 不可用；键盘、背景、工具仍可用。
- 电脑有 `adb`（Android platform-tools）和 `sh`（Linux / macOS / WSL / Git Bash）。Windows 的 CMD/PowerShell 没有 `sh`，可在 Git Bash 或 WSL 中执行安装脚本，或参考脚本手动 `adb push`。
- 一个 DeepSeek API Key（只用 AI 功能时需要）：<https://platform.deepseek.com/>。

## 2. 下载

- Release：<https://github.com/B-bug985/f6-agent-os/releases/latest>  
  下载 `F6-Agent-OS-v1.0.0.zip` 和 `SHA256SUMS.txt`。
- 或 clone：`git clone https://github.com/B-bug985/f6-agent-os.git`

解压后目录应包含 `f6app/`、`install/`、`docs/`、`patches/`、`scripts/`、`README.md`。

## 3. 先备份

安装脚本会自动在设备上打一个 tar 包；但**完整救砖依赖你自己的分区/原厂备份**，仓库不提供固件镜像。建议至少：

```sh
# 设备上现有启动相关文件（如果存在）
adb shell 'cd /userdata && tar -cf /userdata/f6-backup-before-install.tar f6app app 2>/dev/null || true'
adb pull /userdata/f6-backup-before-install.tar .
```

若你还没有分区备份，请先按设备型号用原厂/社区方式备份 `boot`/`system`/`userdata` 等分区（不在本项目范围）。安装脚本的输出里会显示本次自动备份路径 `/userdata/f6-agent-os-backup-<时间>.tar`。

## 4. 安装

在仓库根目录：

```sh
adb devices
sh install/install.sh <adb-serial>
```

例如：`sh install/install.sh 0123456789abcdef`（换成你的序列号）。只有一个设备时可省略序列号。

脚本会：

1. 检查 `adb` 设备与 root 权限（`id -u` 必须为 0）；
2. 把当前 `/userdata/f6app`、`/userdata/app/scanpen`、`/userdata/app/debug.sh` 打包备份到 `/userdata/f6-agent-os-backup-<时间>.tar`；
3. 推送 `f6app/` 到 `/userdata/f6app`（QML、图标、helper、starter 壁纸、Zig 源码等）；
4. 把 `install/scanpen` 安装为 `/userdata/app/scanpen`（boot wrapper），把 `install/debug.sh` 安装为 `/userdata/app/debug.sh`；
5. 可选写入 `/userdata/f6app/logconfig_release.properities`（日志降噪，见 `patches/README.md`）；
6. 如果设置了 `DEEPSEEK_KEY`，写入 `/userdata/f6app/deepseek_key`（权限 600）；
7. 删除 `skip_launcher` / `run_test_once`，`sync` 并重启。

```sh
# 同时写入 Key（推荐）
DEEPSEEK_KEY='sk-你的key' sh install/install.sh <adb-serial>

# 只安装，不重启
sh install/install.sh --no-reboot <adb-serial>
```

安装完成后等待 20–30 秒，屏幕应进入 Claude 风格首页。

> 脚本安装的 `debug.sh` 会在启动早期配置 ADB/MTP、CPU/DMC/GPU governor，并在存在 `/userdata/f6app/scanpen_patched` 时 bind 到 `/oem/scanpen`。它**不会**修改 `/oem` 分区本身；`patches/` 里没有附带原厂或修补二进制。

## 5. 安装后配置

### 5.1 DeepSeek Key

```sh
adb shell 'umask 077; printf %s "sk-你的key" > /userdata/f6app/deepseek_key; chmod 600 /userdata/f6app/deepseek_key'
```

- 文件只在设备上；不要提交/截图/发给别人。
- 换 Key：覆盖该文件即可，无需重启（下次请求读取）。
- 删除 Key：`adb shell rm -f /userdata/f6app/deepseek_key`；AI 会提示「未配置 API Key」。

### 5.2 壁纸

- 默认 4 张 `starter-*.jpg`；可选抓取 100 张 SomeACG 壁纸：见 [WALLPAPERS.md](WALLPAPERS.md)。
- 自定义：`adb push 你的图.jpg /userdata/f6app/wallpapers/`，再进「工具箱 → 背景 → 进入图库」（自动刷新）。

### 5.3 网易云 / B 站登录

- 在音乐页/B 站页点右上角「扫码登录」，用手机 App 扫码确认。
- Cookie 只保存在设备 `/userdata/f6app/netease_cookies.txt`、`bili_cookies.txt`（600）。不进仓库/Release。
- 退出登录用页面按钮，或删除这两个文件后重启。

### 5.4 验证

1. 首页 → 输入框 → 输入「1+1 等于几」→ 发送；能回答说明 Key/WiFi/DeepSeek 正常。
2. 拍照：看到实时取景，点「拍照」后预览，点「发给 AI」；暗时开「补光」。
3. 对话小球：点「对话」→ 黑底小球 → 说话 → 再点小球结束 → 看文字回复。**当前默认不朗读**，不要期待出声（见 FAQ）。
4. 工具箱 → 关于设备：检查电池显示。插墙充应显示「充电中」，拔掉应显示「使用中」；若行为不符，见 FAQ 的阈值说明。
5. 音乐/B 站：搜索一首歌/视频，播放；若网络失败见排错。

## 6. 常见安装问题

| 现象 | 原因 / 处理 |
| --- | --- |
| `adb: no devices/emulators found` | 换数据线/USB 口；确认设备已允许 USB 调试；`adb kill-server && adb devices`。 |
| `adb shell 当前不是 root` | 该固件 ADB 默认非 root；本项目需要 root 写 `/userdata`。请先按你的固件方式获得 root shell；脚本不会自行提权。 |
| 安装后仍进原厂界面 | 检查 `/userdata/app/scanpen` 是否存在且可执行，`/userdata/app/debug.sh` 是否安装；看 `/userdata/f6apptest.log`、`/tmp/net_up.log`。有些固件 boot 脚本路径不同，需要自行把 wrapper 接到原厂启动流程。 |
| 黑屏 / 停在原厂 | 看 `adb logcat`（若可用）或手动执行 `cd /userdata/f6app && qmlscene launcher.qml` 看 QML 报错；也可用 `sh install/uninstall.sh` 先回退。 |
| 启动器里 ADB 掉了 | 需要 `install/debug.sh` 在开机时写 `/tmp/.usb_config`；确认它被原厂 init 脚本 source（本机为 `/etc/init.d/S96setup_scanPen.sh`）。 |
| 没 WiFi | 启动器依赖原厂 `/data/cfg/wpa_supplicant.conf`；先在原厂界面连好 WiFi。看 `/tmp/net_up.log`。 |
| 没有 QML 画面/字体异常 | 需要设备自带的 `qmlscene`、Qt 5.12 QML 模块与 `linuxfb`；字体 `OPPOSans` 不存在时会回退到系统字体。 |
| 壁纸不显示 / 图库为空 | 检查 `/userdata/f6app/wallpapers/` 是否有 jpg/png；`media_server` 是否在运行；进「工具箱 → 背景」会请求 `/launcher/wallpapers`。 |
| 语音小球点开没有声音 | 朗读默认关闭（`speechEnabled=false`）。当前只显示文字；见 FAQ。 |
| 想退回原厂 | 见下一节。 |

## 7. 卸载与恢复

### 7.1 使用脚本

```sh
# 移除启动器、wrapper、debug hook；保留 /userdata/f6app（Key、Cookie、壁纸）
sh install/uninstall.sh <adb-serial>

# 连 /userdata/f6app 一起删除（不可恢复 Key/Cookie/壁纸）
sh install/uninstall.sh --purge <adb-serial>
```

卸载后重启，原厂从 `/oem/scanpen` 启动。自动备份仍在 `/userdata/f6-agent-os-backup-*.tar`。

### 7.2 手动恢复原厂

```sh
adb shell 'rm -f /userdata/app/scanpen /userdata/app/debug.sh /userdata/app/skip_launcher /userdata/app/run_test_once'
adb shell 'rm -f /userdata/f6app/scanpen_patched /userdata/f6app/logconfig_release.properities'
adb shell 'rm -f /userdata/f6app/media_server /userdata/f6app/voice_server'
adb reboot
```

`/oem` 分区从未被写入；只要 `/userdata/app/scanpen` 移除，原厂启动路径就会使用 `/oem/scanpen`。

> 手工删 wrapper 后还想保留启动器时，可把 `install/scanpen` 重新 push 回 `/userdata/app/scanpen`（chmod 755）；`skip_launcher` 文件存在时 wrapper 会直接进原厂。

## 8. 安全与隐私提醒

- 不要把 `/userdata/f6app/deepseek_key`、`netease_cookies.txt`、`bili_cookies.txt`、`/userdata/f6-agent-os-backup-*.tar` 上传到公开仓库或发给别人。
- `uninstall.sh --purge` 会删掉 Key/Cookie/壁纸；先确认你不再需要。
- 第三方服务与接口条款见 [PRIVACY.md](PRIVACY.md) 与 [THIRD_PARTY_NOTICES.md](../THIRD_PARTY_NOTICES.md)。

