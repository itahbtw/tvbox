# MXQ Pro (p291) TV Box — Configuration Backup

Sanitized configuration snapshot of a generic Amlogic TV box after
clean-up/performance tuning. Intended for personal restore onto the
same (or identical) hardware. **This repo is private.**

## Real device specs (firmware lies about several of these)

| Item | Real | Firmware claims |
|---|---|---|
| Board / SoC | p291, Amlogic S905L (Meson-GXLX), 4× Cortex-A53 @ max DVFS 1.0 GHz | — |
| GPU | Mali-450 MP (OpenGL ES 2.0) | — |
| RAM | **1 GB** (sysinfo/zoneinfo) | 4 GB in `/proc/meminfo` (kernel-patched) |
| Storage | 8 GB eMMC, ~3.1 GB data partition | 32 GB marketing |
| OS | Android 9 (SDK 28), kernel 4.9.113, userdebug, factory root | "Android 14" marketing in build id |
| Video | HDMI 1080p60, UI rendered at 1280×720 | 4K marketing |
| Launcher | CleanYourTV (`com.gathin.tvhome`) | — |

## What's in this repo

- `config/lowmemorykiller.txt` — aggressive LMK thresholds for 1 GB RAM
  (`minfree` 64 MB → 320 MB buckets, values in pages)
- `config/zz-performance.rc` — vendor init script applied at
  `sys.boot_completed`: CPU governor responsiveness, LMK sysfs, VM
  cache pressure
- `config/heap-props.txt` — Dalvik heap excerpt from `/vendor/build.prop`
  (full build.prop intentionally excluded)
- `config/clean-your-tv/` — CleanYourTV launcher settings
  (`config.json`, `launcher_settings.xml` with theme signature redacted,
  `wallpaper_rotation.xml` with timestamp zeroed)
- `config/settings-snapshot.txt` — relevant system settings only
- `config/appops-snapshot.txt` — background-run app-op decisions
- `wallpaper.jpg` — current home-screen wallpaper (1920×1080, device file `01.jpg`)
- `restore.sh` — re-applies everything over ADB (review before running)

## Changes this configuration represents

1. Background streaming apps force-stopped + `RUN_IN_BACKGROUND=ignore`
   (launchable normally; they just can't self-start)
2. Caches trimmed (`pm trim-caches`, ~monthly maintenance, plus eMMC `fstrim`)
3. Aggressive LMK for 1 GB real RAM, persisted via config file + init rc
4. Dalvik heap caps sized for 1 GB instead of fake 4 GB:
   `heapsize 384m→192m`, `heapgrowthlimit 256m→128m`, `heapstartsize 50m→16m`
5. Interactive governor: `hispeed_freq` set to the reachable 1.0 GHz max,
   `io_is_busy=1`
6. `vfs_cache_pressure 100→50`
7. Google Assistant (`com.google.android.katniss`) removed entirely
   (uninstalled + deleted from `/system/priv-app/`), not just disabled.
   Google Play services / Play Store were never installed on this firmware.
8. Animations off (all scales `0`) — personal preference, see snapshot
9. Wi-Fi intentionally left **on** (LocalSend discovery/visibility)
10. Developer-Enabler (`com.gelab.devenab`) kept and enabled — it
    re-enables network debugging at boot on this firmware

## Excluded / redacted (deliberately)

- MAC addresses, IP addresses, serial numbers
- Full `/vendor/build.prop` (only the heap excerpt is kept)
- Theme signature value in launcher settings
- Wallpaper-rotation timestamp
- All app data, accounts, tokens, media libraries, downloaded files
- The removed Katniss APK backup (kept off-repo)

## Restore

```bash
# Connect the box over network ADB first, e.g.:
adb connect <box-ip>:5555        # address is yours to supply, never commit it
./restore.sh                      # review the script first; it modifies /vendor + /system
```

`restore.sh` makes on-device backups in `/data/local/tmp/` before
editing system files, and aborts if the device isn't `p291` (override
with `FORCE=1`).

## Notes

- The kernel still *reports* fake 4 GB RAM in `/proc/meminfo` — that part
  is in the vendor kernel and cannot be fixed in-place. What this config
  fixes is the system *behaving* as if it had 4 GB (heap caps + LMK).
- Thermal limit is real: passive throttle at 75 °C, this fanless box
  idles around 61–71 °C. No overclocking in this config.
- LocalSend is left with background-run blocked (foreground use only),
  per owner preference; Wi-Fi stays on for discovery.
