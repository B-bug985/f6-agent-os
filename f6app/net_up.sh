#!/bin/sh
# Bring up WiFi in launcher mode using the same config as the stock scanpen.
# Called from the launcher wrapper in the background. The first few seconds of
# boot are racy, so retry starting wpa_supplicant and wait for a real IP.

LOG=/tmp/net_up.log
echo "net_up start $(date)" >> $LOG

sleep 3
ifconfig wlan0 up >> $LOG 2>&1

get_ip() {
    ifconfig wlan0 2>/dev/null | awk '/inet addr:/{print $2}' | cut -d: -f2 | grep -v '^169\.254\.' | head -1
}

IP=$(get_ip)
if [ -n "$IP" ]; then
    exit 0
fi

round=0
while [ $round -lt 3 ]; do
    if ! pidof wpa_supplicant >/dev/null 2>&1; then
        echo "starting wpa_supplicant round $round" >> $LOG
        wpa_supplicant -B -i wlan0 -c /data/cfg/wpa_supplicant.conf >> $LOG 2>&1
    fi
    i=0
    while [ $i -lt 8 ]; do
        IP=$(get_ip)
        if [ -n "$IP" ]; then
            exit 0
        fi
        sleep 1
        i=$((i + 1))
    done
    round=$((round + 1))
done

echo "restarting dhcpcd $(date)" >> $LOG
killall dhcpcd >> $LOG 2>&1
sleep 1
dhcpcd wlan0 -AL -t 0 >> $LOG 2>&1 &

i=0
while [ $i -lt 20 ]; do
    IP=$(get_ip)
    if [ -n "$IP" ]; then
        exit 0
    fi
    sleep 1
    i=$((i + 1))
done

echo "net_up failed $(date)" >> $LOG
exit 0
