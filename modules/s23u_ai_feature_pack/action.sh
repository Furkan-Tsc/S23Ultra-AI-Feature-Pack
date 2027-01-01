#!/system/bin/sh
MODDIR=${0%/*}
export PATH="/system/bin:/system/xbin:/vendor/bin:/data/adb/ksu/bin"

echo "============================================"
echo " S23 Ultra AI Feature Pack (All-in-One)"
echo "============================================"

echo ""
echo "[1] Config (/data/adb/s23u_aio.conf):"
if [ -f /data/adb/s23u_aio.conf ]; then
    grep -v '^#' /data/adb/s23u_aio.conf | grep '='
else
    echo "  (default: all enabled)"
fi

echo ""
echo "[2] Active Mounts:"
grep -E "/system/lib64|/system/bin/audioserver|/system/etc/floating_feature.xml" /proc/mounts | awk '{print "  " $2 " (" $3 ")"}' || echo "  No active mounts found!"

echo ""
echo "[3] Active Floating Feature Flags:"
for key in \
    SEC_FLOATING_FEATURE_COMMON_CONFIG_AI_VERSION \
    SEC_FLOATING_FEATURE_FRAMEWORK_SUPPORT_NOW_BRIEF \
    SEC_FLOATING_FEATURE_FRAMEWORK_CONFIG_NOW_NUDGE_VERSION \
    SEC_FLOATING_FEATURE_GENAI_CONFIG_LLM_VERSION \
    SEC_FLOATING_FEATURE_MMFW_SUPPORT_TARGET_TRACKING \
    SEC_FLOATING_FEATURE_AUDIO_CONFIG_MULTISOURCE_SEPARATOR \
    SEC_FLOATING_FEATURE_AUDIO_CONFIG_SOUNDALIVE_VERSION \
    SEC_FLOATING_FEATURE_GENAI_SUPPORT_TIME_WEATHER_WALLPAPER \
    SEC_FLOATING_FEATURE_LOCKSCREEN_CONFIG_WALLPAPER_STYLE; do
    line="$(grep -m1 "$key" /system/etc/floating_feature.xml 2>/dev/null | sed 's/^[[:space:]]*//')"
    [ -n "$line" ] && echo "  $line" || echo "  MISSING: $key"
done

echo ""
echo "[4] Runtime Files (/data/local/tmp/mca & /data/sbs):"
echo "  MCA libs : $(ls /data/local/tmp/mca/*.so 2>/dev/null | wc -l) files"
echo "  SBS model: $(ls /data/sbs/ 2>/dev/null | wc -l) files"
echo "  FanCam   : $(ls /data/adb/fancam/*.so 2>/dev/null | wc -l) bind libs"
if [ -f /system/lib64/libC2paDps_stock.camera.samsung.so ]; then
    echo "  C2PA shim: active"
else
    echo "  C2PA shim: inactive"
fi

echo ""
echo "[5] Installed App Versions:"
for pkg in \
    com.sec.android.gallery3d \
    com.sec.android.app.vepreload \
    com.samsung.android.smartsuggestions \
    com.samsung.android.app.aodservice \
    com.samsung.android.vision.model; do
    ver="$(dumpsys package "$pkg" 2>/dev/null | grep -m1 'versionName=' | sed 's/^[[:space:]]*//')"
    if [ -n "$ver" ]; then
        echo "  $pkg -> $ver"
    else
        echo "  $pkg -> NOT INSTALLED"
    fi
done

echo ""
echo "[6] Last Service Log:"
if [ -f "$MODDIR/status.log" ]; then
    cat "$MODDIR/status.log"
else
    echo "  (no status.log yet)"
fi
