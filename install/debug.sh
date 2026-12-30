#!/bin/sh
# /userdata/app/debug.sh
# Sourced by /etc/init.d/S96setup_scanPen.sh before scanpen/launcher starts.

{
  echo "=== debug.sh sourced: $(date) uptime=$(cut -d' ' -f1 /proc/uptime) ==="
  id
} >> /userdata/boot_hook.log 2>&1

# Make USB expose MTP + ADB from the beginning of the boot, so ADB also works
# when the QML launcher (which does not enable ADB itself) is running.
# Create /userdata/f6app/no_adb to opt out.
if [ ! -f /userdata/f6app/no_adb ]; then
    printf "usb_mtp_en\nusb_adb_en\n" > /tmp/.usb_config
fi

# Performance: replace the stock log4cplus TRACE config with WARN.
if [ -f /userdata/f6app/logconfig_release.properities ]; then
    mount --bind /userdata/f6app/logconfig_release.properities /oem/logconfig_release.properities 2>/dev/null
fi

# Optional appConfig override (used for performance experiments).
if [ -f /userdata/f6app/appconfig_override.ini ]; then
    mount --bind /userdata/f6app/appconfig_override.ini /userdata/data/config/appConfig.ini 2>/dev/null
fi

# Startup performance: run the CPU/DDR/GPU governors at maximum clocks.
for c in /sys/devices/system/cpu/cpu[0-9]; do
    echo performance > $c/cpufreq/scaling_governor 2>/dev/null
done
echo performance > /sys/class/devfreq/dmc/governor 2>/dev/null
echo performance > /sys/class/devfreq/ff400000.gpu/governor 2>/dev/null

# If a patched stock scanpen binary is present, bind-mount it over /oem/scanpen.
if [ -f /userdata/f6app/scanpen_patched ]; then
    chmod 755 /userdata/f6app/scanpen_patched 2>/dev/null
    mount --bind /userdata/f6app/scanpen_patched /oem/scanpen 2>/dev/null
fi
