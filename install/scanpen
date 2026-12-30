#!/bin/sh
# /userdata/app/scanpen
# Boot wrapper: show the QML launcher, then either enter stock scanpen or act on a launcher exit code.

export QML2_IMPORT_PATH=/usr/qml
export QV4_FORCE_INTERPRETER=1
export LD_LIBRARY_PATH=/userdata/app:/oem:/usr/lib

# Optional one-shot boot QML test (kept for diagnostics).
if [ -f /userdata/app/run_test_once ]; then
    rm -f /userdata/app/run_test_once
    cd /userdata/f6app || true
    timeout 40 qmlscene boot_test.qml
fi

# Escape hatch: skip the launcher and boot the stock UI.
if [ -f /userdata/app/skip_launcher ]; then
    cd /oem || true
    exec ./scanpen "$@"
fi

cd /userdata/f6app || true

# Bring up WiFi for the launcher; the stock scanpen normally does this.
sh /userdata/f6app/net_up.sh >/dev/null 2>&1 &
net_up_pid=$!

# Voice input helper (records with arecord and uploads to DeepSeek ASR).
/userdata/f6app/voice_server >/tmp/voice_server.log 2>&1 &
voice_pid=$!

# Media helper (NetEase/Bilibili web APIs, QR login, Bilibili video overlay).
/userdata/f6app/media_server >/tmp/media_server.log 2>&1 &
media_pid=$!

qmlscene launcher.qml
rc=$?
echo "launcher rc=$rc $(date)" >> /userdata/f6apptest.log
sleep 1

# Stop the launcher's helpers before handing over to stock.
kill $net_up_pid 2>/dev/null
wait $net_up_pid 2>/dev/null
kill $voice_pid 2>/dev/null
kill $media_pid 2>/dev/null
killall media_server 2>/dev/null
killall gst-launch-1.0 2>/dev/null
killall arecord 2>/dev/null
echo 0 > /sys/class/leds/camera-led/brightness 2>/dev/null
amixer -c 0 sset 'Capture MIC Path' 'MIC OFF' >/dev/null 2>&1
amixer -c 0 sset 'Playback Path' 'OFF' >/dev/null 2>&1

case "$rc" in
    62)
        # Launcher "restart" action
        reboot
        exit 0
        ;;
    63)
        # Launcher "poweroff" action
        poweroff
        exit 0
        ;;
    *)
        # Normal exit / tap "词典笔" / crash: fall back to stock UI.
        cd /oem || true
        exec ./scanpen "$@"
        ;;
esac
