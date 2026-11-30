# Enabling Real-Time Audio Eraser (In-App / Voice Booster) on S23 Ultra (One UI 8.5)

This guide enables Samsung's system-wide **Real-Time Audio Eraser (Voice Booster)** inside third-party and media apps (YouTube, Instagram, browsers, video players, etc.) on the **Samsung Galaxy S23 Ultra (`SM-S918B` - One UI 8.5 / Android 16)** without modifying `/system` (**Knox `0x0` preserved**).

> [!IMPORTANT]
> Use **`v1.2` (`S23U_RealTime_AudioEraser_KSU_v1.2.zip`)** or newer if you also use **My FanCam & Gallery Audio Eraser**. Earlier `v1.1` builds conflicted with Gallery Video Editor (`com.sec.android.app.vepreload`), whereas `v1.2` unifies both stacks cleanly inside `tmpfs`.

---

## Requirements

- **KernelSU** (or **Magisk**) — required because the patched `audioserver` and audio stack libraries must load early via `post-fs-data.sh` before `audioserver` and `zygote` initialize
- **ZygiskNext + LSPosed / Vector**
- **Release archive:** **`S23U_RealTime_AudioEraser_KSU_v1.2.zip`** from this repository's **[Releases](https://github.com/Furkan-Tsc/S23Ultra-AI-Feature-Pack/releases)** page

---

## Installation

### Option A: Standalone (Real-Time Audio Eraser Only)
1. Download **`S23U_RealTime_AudioEraser_KSU_v1.2.zip`** to your phone.
2. Open **KernelSU Manager → Modules → Install**, select the ZIP, and tap **Reboot**.

### Option B: Combined with My FanCam & Gallery Audio Eraser (Recommended Order)
1. First install **`S23U_MyFanCam_AudioEraser`** by following [MyFanCam_AudioEraser.md](MyFanCam_AudioEraser.md) (so `/data/adb/fancam/libveframework.videoeditor.samsung.so`, `libcontextanalyzer_jni.media.samsung.so`, and `/data/adb/ff_s23.xml` are already present).
2. Flash **`S23U_RealTime_AudioEraser_KSU_v1.2.zip`** in **KernelSU Manager → Modules → Install**.
3. **Reboot** the device.

> [!NOTE]
> If you flashed `S23U_RealTime_AudioEraser_KSU_v1.2.zip` *before* installing `S23U_MyFanCam_AudioEraser`, simply **reboot once** after finishing the My FanCam installer so `post-fs-data.sh` stages the FanCam libraries into `/dev/s23u_ae_lib64`.

---

## How It Works Under the Hood

Porting Real-Time Audio Eraser cleanly from Galaxy S26 Ultra (One UI 8.5) to Galaxy S23 Ultra (One UI 8.5) solves three layers systemlessly:

1. **Patched S26 Ultra Audio Stack (`audioserver` + 6 Native Audio Libraries):**
   Extracts `audioserver`, `libaudioflinger.so`, `libaudioflinger_fastpath.so`, `libcorefx.so`, `libvoice_booster.so`, `lib_sag_ai_sound_sep_v2.00.so`, and `libtensorflowlite.audio.samsung.so` from an S26 Ultra firmware dump and applies S23 Ultra HAL compatibility patches to `audioserver` and `libaudioflinger.so`:
   - Disables `Enhanced Dual Speaker` (`Enable[9] -> 0`) and `SB Bypass` (`Enable[11] -> 0`) while keeping `Voice Booster` enabled (`Enable[10] = 1`).
   - Adjusts S23U DSP capability versions (`SoundAlive 900 -> 800`, `SoundBooster 2090 -> 1100`).
   - Bridges `SecAudioParamFlinger` connection keys (`l_device_connect` -> HIDL `connect`) for S23U audio HAL compatibility.

2. **Non-Destructive `floating_feature.xml` Runtime Merge:**
   Reads `/data/adb/ff_s23.xml` (falling back to `/data/local/tmp/ff_s23.xml` or stock `/system/etc/floating_feature.xml`) and dynamically injects `,dvfs_max_45_percent,voice_boost` into `SEC_FLOATING_FEATURE_AUDIO_CONFIG_SOUNDALIVE_VERSION`—preserving **Now Brief**, **Now Nudge**, **Notification Highlights**, **My FanCam**, and **Gallery Audio Eraser (`MULTISOURCE_SEPARATOR`)** flags.

3. **v1.2 Unified `tmpfs` Coexistence Architecture (Fixes Gallery Audio Eraser Conflict):**
   - Earlier `v1.1` mounted `/system/lib64` via `overlay` containing only the 6 audio `.so` files and stacked `/data/adb/fancam/*.so` and `ff_runtime.xml` on top using `/data/adb`-backed `mount --bind`. KernelSU / ZygiskNext (`zn-nsdaemon-zygote`) automatically unmounts `/data/adb`-backed bind-mounts inside app mount namespaces, causing `com.sec.android.app.vepreload` and `com.sec.android.gallery3d` to fall back to stock `libveframework` and stock `floating_feature.xml` (`AudioScanner NOT-USING` / `SIGABRT` crash).
   - **`v1.2`** resolves this in [`modules/s23u_audio_eraser/post-fs-data.sh`](../modules/s23u_audio_eraser/post-fs-data.sh) by staging **all 6 real-time audio libraries + FanCam's `libveframework.videoeditor.samsung.so` and `libcontextanalyzer_jni.media.samsung.so`** together inside a single read-only `32M` `tmpfs` (`/dev/s23u_ae_lib64`) overlay over `/system/lib64`, and staging `ff_runtime.xml` inside a read-only `1M` `tmpfs` (`/dev/s23u_ae_etc/floating_feature.xml`). Because `/dev/s23u_ae_*` lives in `tmpfs` rather than `/data/adb`, every app namespace retains the complete modified stack cleanly.

---

## Uninstall / Rollback

1. Open **KernelSU Manager → Modules**, toggle off or **Remove** **`S23 Ultra Real-Time Audio Eraser (One UI 8.5)`**.
2. **Reboot** the phone (`uninstall.sh` removes the generated `ff_runtime.xml` without touching `/system` or your Gallery Audio Eraser installation).
