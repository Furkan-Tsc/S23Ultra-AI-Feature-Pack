# s23u_ai_feature_pack (KernelSU All-in-One Module v2.3)

Combines all S23 Ultra One UI 9 / Galaxy AI features into a single KernelSU/Magisk module without touching `/system` (Knox `0x0` preserved):

1. Now Brief, Now Nudge & Notification Highlights (`floating_feature.xml` dynamic merge, `src/libc2pa_shim.c` bridge for `VisualCloudCore` C2PA V2 calls when `AI_VERSION >= 20261`, `settings put global`, and `pm enable` Smart Suggestions components in `service.sh`).
2. My FanCam & Gallery / Studio Audio Eraser (One UI 9 `Gallery` + `VideoEditor` with the 12-byte `ExportInfo` Save-as-Copy fix, `libveframework`, `libcontextanalyzer_jni`, MCA/SNAP-to-TFLite bridge, and `/data/sbs` models).
3. Real-Time Audio Eraser / Voice Booster (Patched S26U `audioserver` + 6 audio stack libraries mounted over a shared read-only `/system/lib64` overlay).
4. Photo Ambient (Time & Weather Wallpaper) (sets `TIME_WEATHER_WALLPAPER=V4` and appends `,GENWEATHER` to `WALLPAPER_STYLE` in `floating_feature.xml`; requires `com.samsung.android.vision.model`).

## Configuration (`/data/adb/s23u_aio.conf`)

You can toggle individual feature groups (`1` = enabled, `0` = disabled) and reboot:

```sh
ENABLE_NOW_BRIEF=1
ENABLE_FANCAM_AUDIO_ERASER=1
ENABLE_REALTIME_AUDIO_ERASER=1
ENABLE_PHOTO_AMBIENT=1
INSTALL_BUNDLED_APKS=1
INSTALL_COMPANION_APKS=1
```

## Optional Companion APKs

Place any extra companion APKs (`SmartSuggestions 7.3.30.9`, `GenUIBridge.apk`, `Samsung Vision Model` / `com.samsung.android.vision.model` for Photo Ambient, and optionally `AlwaysOnDisplay 8.9.66.1` if lock-screen Now Bar needs it) into `/sdcard/Download/S23U_AI_Pack_APKs/` before rebooting; `service.sh` tracks each APK by SHA-256 and checks active `/data/app` paths and versions (`15.9.x` for Gallery, `7.5.x` for VideoEditor), so it reinstalls them if a cold reboot on Soft Root reverted them to stock.
