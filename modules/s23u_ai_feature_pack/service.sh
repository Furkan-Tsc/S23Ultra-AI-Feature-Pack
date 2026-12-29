#!/system/bin/sh
MODDIR=${0%/*}
export PATH="/system/bin:/system/xbin:/vendor/bin:/apex/com.android.runtime/bin:/data/adb/ksu/bin"

ENABLE_NOW_BRIEF=1
ENABLE_FANCAM_AUDIO_ERASER=1
ENABLE_REALTIME_AUDIO_ERASER=1
ENABLE_PHOTO_AMBIENT=1
INSTALL_BUNDLED_APKS=1
INSTALL_COMPANION_APKS=1
[ -f /data/adb/s23u_aio.conf ] && . /data/adb/s23u_aio.conf

# Wait for boot completion & PackageManager readiness
WAIT_COUNT=0
while [ "$(getprop sys.boot_completed)" != "1" ] && [ "$WAIT_COUNT" -lt 60 ]; do
    sleep 2
    WAIT_COUNT=$((WAIT_COUNT + 1))
done
WAIT_COUNT=0
while ! pm path android >/dev/null 2>&1 && [ "$WAIT_COUNT" -lt 30 ]; do
    sleep 2
    WAIT_COUNT=$((WAIT_COUNT + 1))
done

LOG_FILE="$MODDIR/status.log"
echo "=== Boot Run $(date '+%Y-%m-%d %H:%M:%S' 2>/dev/null || echo 'now') ===" > "$LOG_FILE"

RESETPROP=""
for cand in /data/adb/ksu/bin/resetprop /data/local/tmp/resetprop "$(command -v resetprop 2>/dev/null || true)"; do
    if [ -n "$cand" ] && [ -x "$cand" ]; then
        RESETPROP="$cand"
        break
    fi
done
if [ -n "$RESETPROP" ]; then
    "$RESETPROP" ro.build.official.release false 2>/dev/null || true
    echo "resetprop: ro.build.official.release=false" >> "$LOG_FILE"
fi

# 1. Apply Now Brief / Now Nudge settings & component unlocks
if [ "$ENABLE_NOW_BRIEF" -eq 1 ]; then
    settings put global sss_enabled 1 2>/dev/null || true
    settings put global nowbrief_enabled 1 2>/dev/null || true
    settings put global smart_suggestions_enabled 1 2>/dev/null || true
    settings put global now_nudge_enabled 1 2>/dev/null || true

    if pm path com.samsung.android.smartsuggestions >/dev/null 2>&1; then
        for comp in \
            com.samsung.android.smartsuggestions/.settings.about.developermode.DeveloperModeActivity \
            com.samsung.android.smartsuggestions/.feature.aisuggestion.ui.activity.SuggestionUiContentActivity \
            com.samsung.android.smartsuggestions/.feature.aisuggestion.ui.appwidget.AiSuggestionAppWidgetReceiver \
            com.samsung.android.smartsuggestions/.feature.aisuggestion.ui.onboarding.OnboardingActivity \
            com.samsung.android.smartsuggestions/.brief.BriefSettingsActivity \
            com.samsung.android.smartsuggestions/.brief.BriefCustomCardManageActivity \
            com.samsung.android.smartsuggestions/.brief.EditableCardActivity \
            com.samsung.android.smartsuggestions/.brief.CustomCardCreateActivity \
            com.samsung.android.smartsuggestions/.nudge.settings.NudgeMainSettingsActivity; do
            pm enable "$comp" >/dev/null 2>&1 || true
        done
        echo "now_brief: globals + SmartSuggestions components enabled" >> "$LOG_FILE"
    else
        echo "now_brief: globals set (SmartSuggestions not installed)" >> "$LOG_FILE"
    fi
fi

# 2. Hash-tracked APK installer (reinstalls if a cold reboot reverted a /data/app update to stock)
MARKER_FILE="$MODDIR/.installed_apks"
touch "$MARKER_FILE" 2>/dev/null || true

is_apk_still_active() {
    APK_BASE="$(basename "$1" | tr 'A-Z' 'a-z')"
    case "$APK_BASE" in
        *gallery*15.9*)
            pm path com.sec.android.gallery3d 2>/dev/null | grep -q '/data/app/' || return 1
            dumpsys package com.sec.android.gallery3d 2>/dev/null | grep -m1 'versionName=' | grep -q '15\.9\.' || return 1
            return 0
            ;;
        *videoeditor*oneui9*)
            pm path com.sec.android.app.vepreload 2>/dev/null | grep -q '/data/app/' || return 1
            dumpsys package com.sec.android.app.vepreload 2>/dev/null | grep -m1 'versionName=' | grep -q '7\.5\.' || return 1
            return 0
            ;;
        *smartsuggestions*)
            pm path com.samsung.android.smartsuggestions 2>/dev/null | grep -q '/data/app/' || return 1
            return 0
            ;;
        *alwaysondisplay*|*aodservice*)
            pm path com.samsung.android.app.aodservice 2>/dev/null | grep -q '/data/app/' || return 1
            return 0
            ;;
        *genuibridge*)
            pm path com.samsung.android.systemui.genuibridge 2>/dev/null | grep -q '/data/app/' || return 1
            return 0
            ;;
        *vision*model*)
            pm path com.samsung.android.vision.model 2>/dev/null | grep -q '/data/app/' || return 1
            return 0
            ;;
        *)
            return 0
            ;;
    esac
}

install_apk_if_needed() {
    APK_PATH="$1"
    [ -f "$APK_PATH" ] || return 0
    APK_HASH="$(sha256sum "$APK_PATH" 2>/dev/null | awk '{print $1}')"
    [ -n "$APK_HASH" ] || return 0
    if grep -qx "$APK_HASH" "$MARKER_FILE" 2>/dev/null; then
        if is_apk_still_active "$APK_PATH"; then
            echo "apk_skip(cached): $(basename "$APK_PATH")" >> "$LOG_FILE"
            return 0
        else
            echo "apk_reinstall(reverted): $(basename "$APK_PATH")" >> "$LOG_FILE"
        fi
    fi

    TMP_APK="/data/local/tmp/_aio_install.apk"
    cp -f "$APK_PATH" "$TMP_APK"
    chmod 0644 "$TMP_APK"
    chown shell:shell "$TMP_APK" 2>/dev/null || true
    chcon u:object_r:shell_data_file:s0 "$TMP_APK" 2>/dev/null || true

    OUT="$(pm install -r -d --dexopt-compiler-filter skip -i com.sec.android.app.samsungapps "$TMP_APK" 2>&1)"
    if printf '%s' "$OUT" | grep -q 'Unknown option'; then
        OUT="$(pm install -r -d -i com.sec.android.app.samsungapps "$TMP_APK" 2>&1)"
    fi
    rm -f "$TMP_APK"

    if printf '%s' "$OUT" | grep -q 'Success'; then
        grep -qx "$APK_HASH" "$MARKER_FILE" 2>/dev/null || echo "$APK_HASH" >> "$MARKER_FILE"
        echo "apk_ok: $(basename "$APK_PATH")" >> "$LOG_FILE"
    else
        echo "apk_fail: $(basename "$APK_PATH") -> $OUT" >> "$LOG_FILE"
    fi
}

if [ "$ENABLE_FANCAM_AUDIO_ERASER" -eq 1 ] && [ "$INSTALL_BUNDLED_APKS" -eq 1 ] && [ -d "$MODDIR/payload/apks" ]; then
    for apk in "$MODDIR/payload/apks/"*.apk; do
        [ -f "$apk" ] && install_apk_if_needed "$apk"
    done
fi

COMPANION_DIR="/sdcard/Download/S23U_AI_Pack_APKs"
if [ "$INSTALL_COMPANION_APKS" -eq 1 ] && [ -d "$COMPANION_DIR" ]; then
    for apk in "$COMPANION_DIR"/*.apk; do
        [ -f "$apk" ] && install_apk_if_needed "$apk"
    done
fi
