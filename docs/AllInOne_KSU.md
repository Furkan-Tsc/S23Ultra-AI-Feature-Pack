# All-in-One KernelSU Module (`s23u_ai_feature_pack` v2.3)

This KernelSU / Magisk module bundles the `S23Ultra-AI-Feature-Pack` features into a single flashable ZIP without modifying `/system` (Knox `0x0` preserved).

## What Is Included in One ZIP

| Feature Group | Included Files & Boot Behavior |
| :--- | :--- |
| Now Brief & Now Nudge & Notification Highlights | Dynamically merges `AI_VERSION=20263`, `NOW_BRIEF`, `NOW_NUDGE_VERSION=2`, and `LLM_VERSION=1.70` onto your device's stock `/system/etc/floating_feature.xml` via read-only `tmpfs`, adds the [`libc2pa_shim.c`](../src/libc2pa_shim.c) library so `VisualCloudCore` does not crash on `C2paLib.enableTrustCheck` when `AI_VERSION >= 20261`, sets `settings put global` flags, and enables hidden Smart Suggestions activities in `service.sh`. |
| My FanCam & Gallery/Studio Audio Eraser | Installs `/data/adb/fancam/*` (including the patched `libveframework.videoeditor.samsung.so` with the `ExportInfo` Save-as-Copy crash fix), `/data/local/tmp/mca/*`, and `/data/sbs/*` models, mounts them over a shared `/system/lib64` overlay, merges `TARGET_TRACKING` / `MEDIA_CONTEXT_ANALYZER` / `MULTISOURCE_SEPARATOR` flags, and installs bundled One UI 9 `Gallery` & `VideoEditor` APKs once. |
| Real-Time Audio Eraser (In-App / Voice Booster) | Stages patched S26U `audioserver` on read-only `tmpfs` (`/dev/s23u_aio_bin`), adds the 6 audio libraries to the same `/system/lib64` overlay (`/dev/s23u_aio_lib64`), and appends `,dvfs_max_45_percent,voice_boost` to `SOUNDALIVE_VERSION`. |
| Photo Ambient (Time & Weather Wallpaper) | Sets `SEC_FLOATING_FEATURE_GENAI_SUPPORT_TIME_WEATHER_WALLPAPER=V4` and appends `,GENWEATHER` to `SEC_FLOATING_FEATURE_LOCKSCREEN_CONFIG_WALLPAPER_STYLE` in `floating_feature.xml` so Weather wallpaper appears under Wallpaper & Style -> Create with AI. Requires `Samsung Vision Model` (`com.samsung.android.vision.model`). |

> [!IMPORTANT]
> **Soft Root vs. KernelSU/Magisk:**
> - KernelSU / Magisk users: Flash `S23U_AI_Feature_Pack_KSU_v2.3.zip` once and reboot normally. All mounts and flags load from one module and survive full reboots.
> - Soft Root users (Root My Galaxy): You can also flash `S23U_AI_Feature_Pack_KSU_v2.3.zip` in KernelSU Manager and apply it with a soft reboot (userspace / `zygote` restart). A full hardware reboot clears soft root, so after a cold reboot you need to re-root and run a soft reboot again. `service.sh` checks whether the `/data/app` updates for `Gallery` and `VideoEditor` are still active on boot and reinstalls them if Android reverted them to stock.

---

## Prerequisites

1. KernelSU / APatch / Magisk with Zygisk Next and LSPosed / Vector
2. CorePatch (4.9) enabled in LSPosed/Vector (Disable signature verification, Disable digest verification, Allow downgrade). Android still requires it for the One UI 9 `Gallery` APK and `GenUIBridge.apk`.

---

## Installation Steps

1. Optional companion APKs for Now Brief and Now Bar:
   Place any companion APKs you want into `/sdcard/Download/S23U_AI_Pack_APKs/` on your phone so the module installs them on first boot:
   - `Samsung Smart Suggestions 7.3.30.9` (from APKMirror)
   - `GenUIBridge.apk` (generated via [tools/GenUIBridge.py](../tools/GenUIBridge.py))
   - `AlwaysOnDisplay 8.9.66.1` (from APKMirror; optional, only needed if lock-screen Now Bar cards do not appear on your current AOD version)
   - `Samsung Vision Model` (`com.samsung.android.vision.model`, from APKMirror; required for Photo Ambient / Weather wallpaper if Galaxy Store does not download it, matching your installed `com.samsung.android.aicore` flavor such as `3.0.02.12`)
   - For Now Brief Custom Cards on `SmartSuggestions 7.3.30.9`: update **Samsung IntelliVoice Services** (`com.samsung.android.intellivoiceservice`) to **`1.3.10.26` or newer** from Galaxy Store, and install the optional `S23U_CustomCard_SIS_Fix_v1.0.apk` LSPosed module scoped to `com.samsung.android.smartsuggestions` (see [modules/customcard_sis_fix/README.md](../modules/customcard_sis_fix/README.md)).
2. Download `S23U_AI_Feature_Pack_KSU_v2.3.zip` from Releases.
3. Open KernelSU Manager -> Modules -> Install and select the ZIP.
   - Conflicting legacy standalone modules (`s23u_audio_eraser`, `floating_feature`) are disabled automatically during install.
4. Reboot normally on persistent KernelSU / Magisk, or run a soft reboot on Soft Root.
5. Tap Action on the module card in KernelSU Manager anytime to check active mounts, `floating_feature.xml` flags, and installed APK versions.

---

## Toggling Features (`/data/adb/s23u_aio.conf`)

You can enable or disable individual feature groups without reflashing (`1` = on, `0` = off), then reboot:

```sh
ENABLE_NOW_BRIEF=1
ENABLE_FANCAM_AUDIO_ERASER=1
ENABLE_REALTIME_AUDIO_ERASER=1
ENABLE_PHOTO_AMBIENT=1
INSTALL_BUNDLED_APKS=1
INSTALL_COMPANION_APKS=1
```

## Building the Module Locally

From Windows PowerShell:

```powershell
powershell -ExecutionPolicy Bypass -File .\tools\build_aio_ksu_module.ps1
# Or without the ~105 MB bundled Gallery/VideoEditor APKs:
powershell -ExecutionPolicy Bypass -File .\tools\build_aio_ksu_module.ps1 -NoBundledApks
```
