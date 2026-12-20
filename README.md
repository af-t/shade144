# Shade144 Transsion OS 16 144Hz Unlock

> Patches your own `magellan_core.jar` at boot: shade, launcher and transitions at 144Hz, every app selectable for 144Hz in Settings. Idle stays at 60Hz.

Systemless module for Transsion OS (XOS / HIOS / itel OS). One zip, no per-firmware jar.

---

## Overview

Transsion OS decides refresh rates in `Magellan` (`/system_ext/framework/magellan_core.jar`). On many models it caps system animations and the shade at 90Hz and offers 144Hz in Settings for only a handful of apps.

Since v2 the module carries no prebuilt jar. A small patcher runs at boot, reads the device's own stock `magellan_core.jar`, patches it and the root manager mounts the result. After a firmware update the jar is patched again automatically.

**Module ID:** `shade144` | **Name:** `Shade144 Transsion OS 16` | **Author:** `wantrelax | wantnpc`

## Features

- System animations, the notification shade, control center and transitions at 144Hz (120Hz on panels without a 144Hz mode)
- Launcher and SystemUI follow the same rate in both High and Auto mode (`com.transsion.launcher3`, `com.transsion.XOSLauncher`, `com.transsion.hilauncher`, `com.android.systemui`)
- Settings > Display > Screen refresh rate > High > Customize App Refresh Rate offers 144Hz for every app, not only the stock whitelist
- Idle stays at 60Hz
- Optional caps for multi-window and screen recording (stock firmware caps both at 60Hz)
- Patched from the device's own jar, so it follows OTA updates
- If the firmware is not supported, nothing is mounted and the stock policy stays

## Requirements

- Transsion OS with `/system_ext/framework/magellan_core.jar`
- Android 15 or newer (API 35), arm64
- KernelSU, KernelSU Next, Magisk or APatch
- A panel with a 144Hz mode for 144Hz (others get 120Hz)

Tested on Infinix HOT 60 Pro (X6885), `X6885-16.3.0.165SP09`, KernelSU Next. Other models and firmwares should work when their Magellan build has the same structure; the installer tells you right away.

## Install

1. Flash the zip in your root manager. The installer runs a test patch and prints whether this firmware is supported.
2. Reboot.
3. For 144Hz, raise the system peak refresh rate once. Selecting High in Settings does not do this on the tested device, and Android caps every window at the peak rate:

```sh
su -c "settings put system peak_refresh_rate 144.0"
# back to stock
su -c "settings put system peak_refresh_rate 120.0"
```

4. Per-app 144Hz: Settings > Display > Screen refresh rate > **High**, then Customize App Refresh Rate and pick 144Hz for the app. These per-app choices only apply in High mode (Auto mode keeps its own 90/60Hz rules).

Stock behaviour that stays: in High mode with peak 144, Magellan uses 120Hz instead of 144Hz while the screen brightness is very low (below about 40/255 on the tested device).

## Settings

All values are read live, no reboot needed. `persist` props survive a reboot; `debug` props win over them until the next reboot (set a `debug` prop to an empty string to fall back).

| Prop | Values | Default | Effect |
|------|--------|---------|--------|
| `persist.sys.shade144.max_fps` | 90, 120, 144 | 144 | Animations, shade, launcher and SystemUI |
| `persist.sys.shade144.mw_fps` | 60, 90, 120, 144 | firmware (60) | Cap while in multi-window / floating window |
| `persist.sys.shade144.rec_fps` | 60, 90, 120, 144 | firmware (60) | Cap while the built-in screen recorder runs |
| `debug.shade144.max_fps` etc. | same | unset | Temporary override |

```sh
su -c "setprop persist.sys.shade144.max_fps 120"
```

## How It Works

```
module.prop            module metadata
system.prop            Transsion game assistant feature flags
customize.sh           install checks + test patch
post-fs-data.sh        patches /system_ext/framework/magellan_core.jar at boot
bin/patcher            the dex patcher (arm64, closed source, prebuilt)
system/system_ext/framework/magellan_core.jar   created at boot, mounted by the manager
patch.log              boot log of the patcher
```

At `post-fs-data` (before module files are mounted) the script compares the stock jar with the one it patched last time. If it changed, the patcher rebuilds the patched jar from it. The patcher finds every target by Magellan's own log strings, not by obfuscated names, adds small helper methods and rewrites the dex (sorted ids, checksums). If a target is missing it refuses and the module mounts nothing.

What the patch changes:

- the animation refresh rate (used for the shade, unlock, transitions, split screen) returns the `max_fps` mode
- the per-app High and Auto mode decisions return the `max_fps` mode for the launcher and SystemUI
- the multi-window and screen recording caps can be raised through `mw_fps` / `rec_fps`
- the "144Hz capable apps" list reported to Settings contains every installed package

## Upgrading from v1

- The WebUI, the whitelist XML overlay, the action button and `whitelist_updater` are gone. Per-app 144Hz is chosen in Settings now.
- The bundled jar is gone; the module no longer replaces your Magellan version with an older one.
- `system.prop` keeps the game assistant flags of v1 except `def_on`, `light_not`, `ray_tracing` and `anti_accidental`, which have no effect.

## Uninstall / Disable

Via manager: **Modules → Shade144 → Remove / Disable → Reboot**.

Manual:

```sh
su -c "touch /data/adb/modules/shade144/disable"
# or remove
su -c "rm -rf /data/adb/modules/shade144"
reboot
```

Optionally restore the peak rate: `su -c "settings put system peak_refresh_rate 120.0"`.

## Troubleshooting

| Issue | Solution |
|-------|----------|
| Still 120Hz | Set `peak_refresh_rate` to 144 (see Install), raise the brightness, check `persist.sys.shade144.max_fps` |
| An app is not at 144Hz | Pick 144Hz for it in Customize App Refresh Rate and use High mode |
| Nothing changed at all | Read `/data/adb/modules/shade144/patch.log`; "patch failed" means this firmware is not supported |
| Bootloop | Boot the manager's safe mode, disable the module, reboot |
| No effect in games | Games have their own FPS limiters |

Refresh rate overlay without developer options: `su -c "service call SurfaceFlinger 1034 i32 1"` (off: `i32 0`).

Open an issue with: manager and version, `getprop ro.build.fingerprint`, and `patch.log`.

## Development

```sh
./scripts/release.sh                     # dist/shade144-<version>.zip
VERSION=v2.0.1 ./scripts/release.sh      # version from a tag
```

CI syntax-checks the scripts and packs the zip on every push; a `v*` tag publishes the zip as a release. The patcher is built outside this repository and committed as `prebuilt/arm64-v8a/patcher`.

## License

MIT for the scripts in this repository. `prebuilt/arm64-v8a/patcher` is distributed as a binary only.

## Disclaimer

- Use at your own risk. The module changes the display refresh policy.
- No guarantee of stable 144Hz in all apps - depends on workload and thermals.
