#!/usr/bin/env bash
# Restore MXQ Pro (p291) configuration over ADB.
#
# SAFETY NOTES
# - Review this script before running. It modifies /vendor and /system.
# - On-device backups are written to /data/local/tmp/ before each edit.
# - No IP addresses, MAC addresses, or serials are embedded in this repo.
#   Connect/specificy the device yourself, e.g.:
#       adb connect <box-ip>:5555
#       ADB_SERIAL=<box-ip>:5555 ./restore.sh
# - Aborts unless ro.product.device is p291 (override with FORCE=1).
set -euo pipefail

cd "$(dirname "$0")"
if [[ -n "${ADB_SERIAL:-}" ]]; then export ANDROID_SERIAL="$ADB_SERIAL"; fi

sh()   { adb shell "$@"; }
root() { adb shell su 0 sh -c "$1"; }
step() { printf '\n=== %s ===\n' "$*"; }

DEVICE="$(adb shell getprop ro.product.device | tr -d '\r')"
if [[ "$DEVICE" != "p291" && "${FORCE:-0}" != "1" ]]; then
  echo "Aborting: expected device p291, got '$DEVICE' (set FORCE=1 to override)" >&2
  exit 1
fi

step "Animations off"
sh settings put global window_animation_scale 0
sh settings put global transition_animation_scale 0
sh settings put global animator_duration_scale 0

step "Background apps: force-stop + block background autostart"
BG_APPS=(
  com.s0und.s0undtv com.ion.tv org.smarttube.stable com.nuvio.tv
  is.xyz.mpv com.phlox.tvwebbrowser.gecko org.localsend.localsend_app
  dev.imranr.obtainium me.zhanghai.android.files
)
for pkg in "${BG_APPS[@]}"; do
  sh am force-stop "$pkg" || true
  sh cmd appops set "$pkg" RUN_IN_BACKGROUND ignore || true
done
# Developer-Enabler intentionally left enabled/allowed (re-enables
# network debugging at boot on this firmware). Do not remove.

step "Trim caches + fstrim data"
sh pm trim-caches 2G || true
root 'fstrim -v /data' || true

step "Remove Google Assistant entirely (katniss)"
if sh pm path com.google.android.katniss >/dev/null 2>&1; then
  sh pm uninstall --user 0 com.google.android.katniss || true
  root 'mount -o remount,rw /system && rm -rf /system/priv-app/Katniss && mount -o remount,ro /system' || true
fi

step "Dalvik heap caps for real 1 GB RAM (persistent in /vendor/build.prop)"
root 'cp /vendor/build.prop /data/local/tmp/vendor_build.prop.bak'
root 'mount -o remount,rw /vendor'
root "sed -i 's/^dalvik.vm.heapsize=.*/dalvik.vm.heapsize=192m/' /vendor/build.prop"
root "sed -i 's/^dalvik.vm.heapgrowthlimit=.*/dalvik.vm.heapgrowthlimit=128m/' /vendor/build.prop"
root "sed -i 's/^dalvik.vm.heapstartsize=.*/dalvik.vm.heapstartsize=16m/' /vendor/build.prop"
root 'mount -o remount,ro /vendor'
root 'setprop dalvik.vm.heapsize 192m; setprop dalvik.vm.heapgrowthlimit 128m; setprop dalvik.vm.heapstartsize 16m'

step "Aggressive LMK config (persistent)"
root 'cp /vendor/etc/lowmemorykiller.txt /data/local/tmp/lowmemorykiller.txt.bak'
adb push config/lowmemorykiller.txt /data/local/tmp/lowmemorykiller.txt >/dev/null
root 'mount -o remount,rw /vendor && cp /data/local/tmp/lowmemorykiller.txt /vendor/etc/lowmemorykiller.txt && chmod 644 /vendor/etc/lowmemorykiller.txt && mount -o remount,ro /vendor'
root 'echo 16384,28672,36864,46080,57344,81920 > /sys/module/lowmemorykiller/parameters/minfree'

step "Boot-time performance script (governor + LMK + VM)"
adb push config/zz-performance.rc /data/local/tmp/zz-performance.rc >/dev/null
root 'mount -o remount,rw /vendor && cp /data/local/tmp/zz-performance.rc /vendor/etc/init/zz-performance.rc && chmod 644 /vendor/etc/init/zz-performance.rc && chown root:root /vendor/etc/init/zz-performance.rc && mount -o remount,ro /vendor'
root 'restorecon /vendor/etc/init/zz-performance.rc' || true
root 'echo 1000000 > /sys/devices/system/cpu/cpufreq/policy0/interactive/hispeed_freq'
root 'echo 1 > /sys/devices/system/cpu/cpufreq/policy0/interactive/io_is_busy'
root 'echo 50 > /proc/sys/vm/vfs_cache_pressure'

step "Wallpaper (optional)"
WP_DIR="/sdcard/Android/data/com.gathin.tvhome/files/wallpapers"
if [[ -f wallpaper.jpg ]]; then
  OWNER="$(sh stat -c '%U:%G' "$WP_DIR/01.jpg" 2>/dev/null | tr -d '\r' || true)"
  adb push wallpaper.jpg "$WP_DIR/01.jpg.new" >/dev/null
  root "mv $WP_DIR/01.jpg.new $WP_DIR/01.jpg && chmod 660 $WP_DIR/01.jpg" || true
  if [[ -n "$OWNER" ]]; then root "chown $OWNER $WP_DIR/01.jpg" || true; fi
  sh am force-stop com.gathin.tvhome || true
  sh input keyevent 3 || true   # HOME
else
  echo "wallpaper.jpg not present, skipping"
fi

step "Done — reboot recommended"
echo "Reboot the box to verify boot-persistent edits:  adb reboot"
