#!/bin/sh
# Remove F6 Agent OS from the device and boot back into the stock scanpen UI.
#
# Usage:
#   sh install/uninstall.sh              # remove launcher, keep /userdata/f6app data
#   sh install/uninstall.sh --purge      # also delete /userdata/f6app (key, cookies, wallpapers)
#   sh install/uninstall.sh --no-reboot
#   sh install/uninstall.sh <adb-serial>
#
# Notes:
#   - This does not touch /oem or the BBK firmware; the stock /oem/scanpen is used again.
#   - Installer backups are kept at /userdata/f6-agent-os-backup-*.tar.
#   - With --purge, API key, login cookies, cache and downloaded wallpapers are deleted.
set -eu

ADB_BIN="${ADB:-adb}"
NO_REBOOT=0
PURGE=0
SERIAL=""
for arg in "$@"; do
    case "$arg" in
        --no-reboot) NO_REBOOT=1 ;;
        --purge) PURGE=1 ;;
        --serial=*) SERIAL="${arg#--serial=}" ;;
        -h|--help) sed -n '2,16p' "$0"; exit 0 ;;
        -*) echo "未知参数: $arg" >&2; exit 2 ;;
        *) SERIAL="$arg" ;;
    esac
done

adbs() {
    if [ -n "$SERIAL" ]; then "$ADB_BIN" -s "$SERIAL" "$@"; else "$ADB_BIN" "$@"; fi
}

adbs get-state >/dev/null 2>&1 || { echo "没有找到 ADB 设备" >&2; exit 1; }
UID_NOW="$(adbs shell 'id -u' 2>/dev/null | tr -d '\r\n ')"
[ "$UID_NOW" = "0" ] || { echo "adb shell 不是 root（uid=$UID_NOW）" >&2; exit 1; }

echo "==> 停止 helper / 视频 / 语音"
adbs shell 'wget -qO- http://127.0.0.1:8765/speak/stop >/dev/null 2>&1 || true; wget -qO- http://127.0.0.1:8765/cancel >/dev/null 2>&1 || true; wget -qO- http://127.0.0.1:8765/audio/off >/dev/null 2>&1 || true; wget -qO- http://127.0.0.1:8766/camera/preview/stop >/dev/null 2>&1 || true; wget -qO- http://127.0.0.1:8766/bili/video/stop >/dev/null 2>&1 || true; killall -q media_server voice_server gst-launch-1.0 arecord 2>/dev/null || true'

echo "==> 移除启动 wrapper 与 debug hook"
adbs shell 'rm -f /userdata/app/scanpen /userdata/app/debug.sh /userdata/app/skip_launcher /userdata/app/run_test_once'

if [ "$PURGE" -eq 1 ]; then
    echo "==> --purge: 删除 /userdata/f6app（包括 API Key、Cookie、壁纸、缓存）"
    adbs shell 'rm -rf /userdata/f6app'
else
    echo "==> 保留 /userdata/f6app；删除性能补丁与日志覆盖"
    adbs shell 'rm -f /userdata/f6app/scanpen_patched /userdata/f6app/scanpen_patched_monkeyonly /userdata/f6app/logconfig_release.properities'
fi

if [ "$NO_REBOOT" -eq 0 ]; then
    echo "==> 重启回原厂界面"
    adbs shell 'sync; reboot' >/dev/null 2>&1 || true
    echo "已发送重启。原厂界面会从 /oem/scanpen 启动。"
else
    echo "已移除，未重启。执行 'adb reboot' 后生效。"
fi
