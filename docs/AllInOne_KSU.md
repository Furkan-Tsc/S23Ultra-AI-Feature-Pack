# All-in-One KernelSU Module (`s23u_ai_feature_pack` v2.0)

This KernelSU / Magisk module bundles the `S23Ultra-AI-Feature-Pack` features into a single flashable ZIP without modifying `/system` (Knox `0x0` preserved).

## What Is Included in One ZIP

| Feature Group | Included Files & Boot Behavior |
| :--- | :--- |
| **Now Brief & Now Nudge & Notification Highlights** | Dynamically merges `AI_VERSION=20263`, `NOW_BRIEF`, `NOW_NUDGE_VERSION=2`, and `LLM_VERSION=1.70` onto your device's stock `/system/etc/floating_feature.xml` via read-only `tmpfs`, plus sets `settings put global` flags and enables hidden Smart Suggestions activities in `service.sh`. |
| **My FanCam & Gallery/Studio Audio Eraser** | Installs `/data/adb/fancam/*` (including the patched `libveframework.videoeditor.samsung.so` with the `ExportInfo` Save-as-Copy crash fix), `/data/local/tmp/mca/*`, and `/data/sbs/*` models, mounts them over a shared `/system/lib64` overlay, merges `TARGET_TRACKING` / `MEDIA_CONTEXT_ANALYZER` / `MULTISOURCE_SEPARATOR` flags, and installs bundled One UI 9 `Gallery` & `VideoEditor` APKs once. |
| **Real-Time Audio Eraser (In-App / Voice Booster)** | Stages patched S26U `audioserver` on read-only `tmpfs` (`/dev/s23u_aio_bin`), adds the 6 audio libraries to the same `/system/lib64` overlay (`/dev/s23u_aio_lib64`), and appends `,dvfs_max_45_percent,voice_boost` to `SOUNDALIVE_VERSION`. |

> [!IMPORTANT]
> **Soft Root vs. KernelSU/Magisk:**
> - KernelSU / Magisk users: Flash `S23U_AI_Feature_Pack_KSU_v2.0.zip` once and reboot. All mounts and flags load from one module and survive reboots.
> - Soft Root users (no persistent KSU `post-fs-data`): Keep using the Termux guides ([NowBrief_NowNudge.md](NowBrief_NowNudge.md) + [MyFanCam_AudioEraser.md](MyFanCam_AudioEraser.md)), since Soft Root drops boot mounts on reboot.

---

## Prerequisites

1. KernelSU / APatch / Magisk with Zygisk Next and LSPosed / Vector
2. CorePatch (4.9) enabled in LSPosed/Vector (Disable signature verification, Disable digest verification, Allow downgrade). Android still requires it for the One UI 9 `Gallery` APK and `GenUIBridge.apk`.

---

## Installation Steps

1. Optional companion APKs for Now Brief, Now Bar, and Notification Highlights:
   Place any downloaded companion APKs into `/sdcard/Download/S23U_AI_Pack_APKs/` on your phone so the module installs them on first boot:
   - `Samsung Smart Suggestions 7.3.30.9` (from APKMirror)
   - `AlwaysOnDisplay 8.9.66.1` (from APKMirror, for Now Bar)
   - `GenUIBridge.apk` (generated via [tools/GenUIBridge.py](../tools/GenUIBridge.py))
   - `NotiHighlightsAI.apk` ([Samsung-NotiHighlights-AI](https://github.com/Furkan-Tsc/Samsung-NotiHighlights-AI); enable its Xposed scope in Vector/LSPosed)
2. Download `S23U_AI_Feature_Pack_KSU_v2.0.zip` from Releases.
3. Open KernelSU Manager -> Modules -> Install and select the ZIP.
   - Conflicting legacy standalone modules (`s23u_audio_eraser`, `floating_feature`) are disabled automatically during install.
4. Reboot.
5. Tap Action on the module card in KernelSU Manager anytime to check active mounts, `floating_feature.xml` flags, and installed APK versions.

---

## Toggling Features (`/data/adb/s23u_aio.conf`)

You can enable or disable individual feature groups without reflashing (`1` = on, `0` = off), then reboot:

```sh
ENABLE_NOW_BRIEF=1
ENABLE_FANCAM_AUDIO_ERASER=1
ENABLE_REALTIME_AUDIO_ERASER=1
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
