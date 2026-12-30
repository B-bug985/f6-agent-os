#!/bin/sh
# F6 Agent OS installer (BBK 词典笔 F6 / D22NK130, rooted ADB required)
#
# Usage:
#   sh install/install.sh                 # auto-select the only adb device
#   sh install/install.sh <adb-serial>    # pick a device
#   DEEPSEEK_KEY='sk-...' sh install/install.sh <serial>
#   sh install/install.sh --no-reboot
#
# What it does:
#   1. Backs up the current /userdata/f6app and /userdata/app/scanpen|debug.sh
#   2. Pushes the app, helper binaries, icons and starter wallpapers
#   3. Replaces the boot wrapper and installs the debug hook (ADB + tuning)
#   4. Optionally writes the DeepSeek API key (if DEEPSEEK_KEY is set)
#   5. Reboots into the launcher
#
# It does NOT include or modify BBK firmware, /oem binaries, API keys or login cookies.
set -eu

ADB_BIN="${ADB:-adb}"
NO_REBOOT=0
SERIAL=""
for arg in "$@"; do
    case "$arg" in
        --no-reboot) NO_REBOOT=1 ;;
        --serial=*) SERIAL="${arg#--serial=}" ;;
        -h|--help) sed -n '2,22p' "$0"; exit 0 ;;
        -*) echo "未知参数: $arg" >&2; exit 2 ;;
        *) SERIAL="$arg" ;;
    esac
done

case "$0" in
    */*) HERE="$(cd "$(dirname "$0")" && pwd)" ;;
    *) HERE="$(pwd)" ;;
esac
ROOT="$(cd "$HERE/.." && pwd)"
APP="$ROOT/f6app"
WRAPPER="$ROOT/install/scanpen"
HOOK="$ROOT/install/debug.sh"

[ -f "$APP/launcher.qml" ] || { echo "找不到 $APP/launcher.qml，请在解压后的仓库根目录运行" >&2; exit 1; }
[ -f "$WRAPPER" ] || { echo "找不到 $WRAPPER" >&2; exit 1; }
[ -f "$HOOK" ] || { echo "找不到 $HOOK" >&2; exit 1; }

adbs() {
    if [ -n "$SERIAL" ]; then "$ADB_BIN" -s "$SERIAL" "$@"; else "$ADB_BIN" "$@"; fi
}

echo "==> 检查 ADB 设备"
adbs get-state >/dev/null 2>&1 || {
    echo "没有找到 ADB 设备。请先连接设备并确认 'adb devices' 显示 device。" >&2
    echo "若设备未开启 ADB，请先按你所用固件的方式开启 ADB/root shell。" >&2
    exit 1
}
UID_NOW="$(adbs shell 'id -u' 2>/dev/null | tr -d '\r\n ')"
if [ "$UID_NOW" != "0" ]; then
    echo "adb shell 当前不是 root（uid=$UID_NOW）。本项目需要能写入 /userdata 和 /userdata/app 的 root shell。" >&2
    exit 1
fi
echo "    device: $(adbs get-serialno 2>/dev/null | tr -d '\r\n')  (root ok)"

STAMP="$(date +%Y%m%d-%H%M%S)"
BACKUP="/userdata/f6-agent-os-backup-$STAMP.tar"
echo "==> 备份现有 /userdata/f6app 与 /userdata/app/scanpen"
adbs shell "cd /userdata && tar -cf '$BACKUP' f6app app/scanpen app/debug.sh 2>/dev/null || true; ls -l '$BACKUP' 2>/dev/null || true"

echo "==> 推送 F6 Agent OS 到 /userdata/f6app"
adbs shell 'mkdir -p /userdata/f6app /userdata/app'
adbs push "$APP/." /userdata/f6app/ >/dev/null
adbs shell 'chmod 755 /userdata/f6app/media_server /userdata/f6app/voice_server /userdata/f6app/net_up.sh /userdata/f6app/scanpen_wrapper.sh 2>/dev/null || true'

# Optional log config override; safe to remove later.
if [ -f "$ROOT/patches/logconfig_release.properities" ]; then
    adbs push "$ROOT/patches/logconfig_release.properities" /userdata/f6app/logconfig_release.properities >/dev/null
fi

echo "==> 安装启动 wrapper 与 debug hook"
adbs push "$WRAPPER" /userdata/app/scanpen >/dev/null
adbs push "$HOOK" /userdata/app/debug.sh >/dev/null
adbs shell 'chmod 755 /userdata/app/scanpen /userdata/app/debug.sh; rm -f /userdata/app/skip_launcher /userdata/app/run_test_once'

if [ -n "${DEEPSEEK_KEY:-}" ]; then
    echo "==> 写入 DeepSeek API Key（仅保存在设备）"
    printf '%s' "$DEEPSEEK_KEY" | adbs shell 'umask 077; cat > /userdata/f6app/deepseek_key; chmod 600 /userdata/f6app/deepseek_key'
elif adbs shell '[ -f /userdata/f6app/deepseek_key ] && echo yes' 2>/dev/null | grep -q yes; then
    echo "==> 设备上已有 deepseek_key，保留"
else
    echo ""
    echo "!! 尚未配置 DeepSeek API Key。装完后可执行："
    echo "   adb shell 'printf %s \"sk-你的key\" > /userdata/f6app/deepseek_key; chmod 600 /userdata/f6app/deepseek_key'"
    echo "   或重新运行: DEEPSEEK_KEY='sk-...' sh install/install.sh"
fi

if [ "$NO_REBOOT" -eq 0 ]; then
    echo "==> 重启设备进入 F6 Agent OS"
    adbs shell 'sync; reboot' >/dev/null 2>&1 || true
    echo "已发送重启。等待 20-30 秒后，若看到 Claude 风格界面即安装成功。"
else
    echo "已安装，未重启。执行 'adb reboot' 后生效。"
fi
echo "备份文件: $BACKUP（设备上）"
echo "恢复原厂: sh install/uninstall.sh${SERIAL:+ $SERIAL}"
