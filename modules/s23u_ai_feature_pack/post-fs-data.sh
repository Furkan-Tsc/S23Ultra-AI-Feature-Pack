#!/system/bin/sh
MODDIR=${0%/*}
export PATH="/system/bin:/system/xbin:/vendor/bin:/data/adb/ksu/bin"

ENABLE_NOW_BRIEF=1
ENABLE_FANCAM_AUDIO_ERASER=1
ENABLE_REALTIME_AUDIO_ERASER=1
ENABLE_PHOTO_AMBIENT=1
[ -f /data/adb/s23u_aio.conf ] && . /data/adb/s23u_aio.conf

[ -f "$MODDIR/payload/audio/bin/audioserver" ] && {
    chown 0:2000 "$MODDIR/payload/audio/bin/audioserver"
    chmod 0755 "$MODDIR/payload/audio/bin/audioserver"
    chcon u:object_r:audioserver_exec:s0 "$MODDIR/payload/audio/bin/audioserver" 2>/dev/null || true
}

[ -d "$MODDIR/payload/c2pa" ] && {
    chown -R 0:0 "$MODDIR/payload/c2pa"
    chmod 0755 "$MODDIR/payload/c2pa"
    chmod 0644 "$MODDIR/payload/c2pa"/*.so 2>/dev/null || true
    chcon u:object_r:system_lib_file:s0 "$MODDIR/payload/c2pa" "$MODDIR/payload/c2pa"/*.so 2>/dev/null || true
}

[ -d "$MODDIR/payload/audio/lib64" ] && {
    chown -R 0:0 "$MODDIR/payload/audio/lib64"
    chmod 0755 "$MODDIR/payload/audio/lib64"
    chmod 0644 "$MODDIR/payload/audio/lib64"/*.so 2>/dev/null || true
    chcon u:object_r:system_lib_file:s0 "$MODDIR/payload/audio/lib64" "$MODDIR/payload/audio/lib64"/*.so 2>/dev/null || true
}

# Re-apply labels/permissions for /data runtime payloads
[ -d /data/local/tmp/mca ] && {
    chmod 0755 /data/local/tmp/mca /data/local/tmp/mca/*.so /data/local/tmp/mca/models 2>/dev/null || true
    chmod 0644 /data/local/tmp/mca/models/*.dlc 2>/dev/null || true
    chcon -R u:object_r:system_file:s0 /data/local/tmp/mca 2>/dev/null || true
}
[ -d /data/sbs ] && {
    chmod 0755 /data/sbs 2>/dev/null || true
    chmod 0644 /data/sbs/* 2>/dev/null || true
    chcon -R u:object_r:system_file:s0 /data/sbs 2>/dev/null || true
}

if nsenter -t 1 -m -- true 2>/dev/null; then
    USE_NSENTER=1
else
    USE_NSENTER=0
fi

run_ns() {
    if [ "$USE_NSENTER" -eq 1 ]; then
        nsenter -t 1 -m -- "$@"
    else
        "$@"
    fi
}

umount_all() {
    TARGET="$1"
    i=0
    while [ "$i" -lt 5 ]; do
        run_ns umount -l "$TARGET" 2>/dev/null || break
        i=$((i + 1))
    done
}

# 1. Unified /system/lib64 overlay on read-only tmpfs (/dev/s23u_aio_lib64)
#    Survives KSU/ZygiskSU /data/adb unmounts and avoids stacking two overlays.
if [ "$ENABLE_REALTIME_AUDIO_ERASER" -eq 1 ] || [ "$ENABLE_FANCAM_AUDIO_ERASER" -eq 1 ] || [ "$ENABLE_NOW_BRIEF" -eq 1 ]; then
    if run_ns grep -qE " /system/lib64 overlay " /proc/mounts; then
        if [ "$ENABLE_NOW_BRIEF" -eq 1 ] && [ ! -f /dev/s23u_aio_lib64/libC2paDps_stock.camera.samsung.so ]; then
            umount_all /system/lib64
        fi
    fi
    if ! run_ns grep -qE " /system/lib64 overlay " /proc/mounts; then
        for f in libveframework.videoeditor.samsung.so libcontextanalyzer_jni.media.samsung.so; do
            umount_all "/system/lib64/$f"
        done

        umount_all /dev/s23u_aio_lib64
        run_ns mkdir -p /dev/s23u_aio_lib64
        run_ns mount -t tmpfs -o size=48M,mode=0755 tmpfs /dev/s23u_aio_lib64

        if run_ns sh -c '
            MOD="$1"
            RT="$2"
            FC="$3"
            NB="$4"
            COPIED=0
            if [ "$RT" -eq 1 ] && [ -d "$MOD/payload/audio/lib64" ]; then
                cp -f "$MOD"/payload/audio/lib64/*.so /dev/s23u_aio_lib64/ || exit 1
                COPIED=1
            fi
            if [ "$FC" -eq 1 ]; then
                for f in libveframework.videoeditor.samsung.so libcontextanalyzer_jni.media.samsung.so; do
                    SRC=""
                    if [ -f "$MOD/payload/fancam/$f" ]; then
                        SRC="$MOD/payload/fancam/$f"
                    elif [ -f "/data/adb/fancam/$f" ]; then
                        SRC="/data/adb/fancam/$f"
                    fi
                    if [ -n "$SRC" ]; then
                        cp -f "$SRC" "/dev/s23u_aio_lib64/$f" || exit 1
                        COPIED=1
                    fi
                done
            fi
            if [ "$NB" -eq 1 ] && [ -f "$MOD/payload/c2pa/libC2paDps.camera.samsung.so" ] && [ -f /system/lib64/libC2paDps.camera.samsung.so ]; then
                STOCK_SZ="$(wc -c < /system/lib64/libC2paDps.camera.samsung.so 2>/dev/null | tr -d " ")"
                if [ -n "$STOCK_SZ" ] && [ "$STOCK_SZ" -gt 1048576 ]; then
                    cp -f /system/lib64/libC2paDps.camera.samsung.so /dev/s23u_aio_lib64/libC2paDps_stock.camera.samsung.so || exit 1
                    cp -f "$MOD/payload/c2pa/libC2paDps.camera.samsung.so" /dev/s23u_aio_lib64/libC2paDps.camera.samsung.so || exit 1
                    COPIED=1
                fi
            fi
            [ "$COPIED" -eq 1 ] || exit 1
            chown 0:0 /dev/s23u_aio_lib64 /dev/s23u_aio_lib64/*.so &&
            chmod 0755 /dev/s23u_aio_lib64 &&
            chmod 0644 /dev/s23u_aio_lib64/*.so &&
            chcon u:object_r:system_lib_file:s0 /dev/s23u_aio_lib64 /dev/s23u_aio_lib64/*.so
        ' sh "$MODDIR" "$ENABLE_REALTIME_AUDIO_ERASER" "$ENABLE_FANCAM_AUDIO_ERASER" "$ENABLE_NOW_BRIEF"; then
            run_ns mount -o remount,ro /dev/s23u_aio_lib64
            run_ns mount -t overlay overlay -o "ro,lowerdir=/dev/s23u_aio_lib64:/system/lib64" /system/lib64
        else
            umount_all /dev/s23u_aio_lib64
        fi
    fi
fi

# 2. Patched S26U audioserver on read-only tmpfs -> bind-mounted onto /system/bin/audioserver
if [ "$ENABLE_REALTIME_AUDIO_ERASER" -eq 1 ] && [ -f "$MODDIR/payload/audio/bin/audioserver" ]; then
    umount_all /system/bin/audioserver
    umount_all /dev/s23u_aio_bin
    run_ns mkdir -p /dev/s23u_aio_bin
    run_ns mount -t tmpfs -o size=8M,mode=0755 tmpfs /dev/s23u_aio_bin
    if run_ns sh -c '
        cp -f "$1/payload/audio/bin/audioserver" /dev/s23u_aio_bin/audioserver &&
        chown 0:2000 /dev/s23u_aio_bin /dev/s23u_aio_bin/audioserver &&
        chmod 0755 /dev/s23u_aio_bin /dev/s23u_aio_bin/audioserver &&
        chcon u:object_r:system_file:s0 /dev/s23u_aio_bin &&
        chcon u:object_r:audioserver_exec:s0 /dev/s23u_aio_bin/audioserver
    ' sh "$MODDIR"; then
        run_ns mount -o remount,ro /dev/s23u_aio_bin
        run_ns mount --bind /dev/s23u_aio_bin/audioserver /system/bin/audioserver
    else
        umount_all /dev/s23u_aio_bin
    fi
fi

# 3. Dynamically merge device's stock floating_feature.xml onto read-only tmpfs (/dev/s23u_aio_etc)
if [ "$ENABLE_NOW_BRIEF" -eq 1 ] || [ "$ENABLE_FANCAM_AUDIO_ERASER" -eq 1 ] || [ "$ENABLE_REALTIME_AUDIO_ERASER" -eq 1 ] || [ "$ENABLE_PHOTO_AMBIENT" -eq 1 ]; then
    umount_all /system/etc/floating_feature.xml
    umount_all /dev/s23u_aio_etc

    FF_STOCK="/system/etc/floating_feature.xml"
    if [ -f "$FF_STOCK" ] && grep -q '</SecFloatingFeatureSet>' "$FF_STOCK"; then
        mkdir -p /data/adb/fancam
        if [ ! -f /data/adb/fancam/ff_backup.xml ]; then
            cp -f "$FF_STOCK" /data/adb/fancam/ff_backup.xml
            chmod 0644 /data/adb/fancam/ff_backup.xml
        fi

        FF_TMP="$MODDIR/ff_runtime.xml.tmp"
        FF_OUT="$MODDIR/ff_runtime.xml"

        STRIP_PATTERN='</SecFloatingFeatureSet>'
        if [ "$ENABLE_NOW_BRIEF" -eq 1 ]; then
            STRIP_PATTERN="$STRIP_PATTERN|SEC_FLOATING_FEATURE_FRAMEWORK_SUPPORT_PERSONALIZED_DATA_CORE|SEC_FLOATING_FEATURE_FRAMEWORK_SUPPORT_AI_BRIEF_FOR_UT|SEC_FLOATING_FEATURE_FRAMEWORK_SUPPORT_NOW_BRIEF|SEC_FLOATING_FEATURE_FRAMEWORK_CONFIG_NOW_NUDGE_VERSION|SEC_FLOATING_FEATURE_GENAI_CONFIG_LLM_VERSION"
        fi
        if [ "$ENABLE_FANCAM_AUDIO_ERASER" -eq 1 ]; then
            STRIP_PATTERN="$STRIP_PATTERN|SEC_FLOATING_FEATURE_MMFW_SUPPORT_TARGET_TRACKING|SEC_FLOATING_FEATURE_MMFW_SUPPORT_MEDIA_CONTEXT_ANALYZER|SEC_FLOATING_FEATURE_MMFW_CONFIG_MEDIA_CONTEXT_ANALYZER_CORE|SEC_FLOATING_FEATURE_AUDIO_CONFIG_MULTISOURCE_SEPARATOR"
        fi

        grep -v -E "$STRIP_PATTERN" "$FF_STOCK" > "$FF_TMP"

        if [ "$ENABLE_NOW_BRIEF" -eq 1 ]; then
            sed -i 's|<SEC_FLOATING_FEATURE_COMMON_CONFIG_AI_VERSION>[^<]*</SEC_FLOATING_FEATURE_COMMON_CONFIG_AI_VERSION>|<SEC_FLOATING_FEATURE_COMMON_CONFIG_AI_VERSION>20263</SEC_FLOATING_FEATURE_COMMON_CONFIG_AI_VERSION>|g' "$FF_TMP"
            printf '    <SEC_FLOATING_FEATURE_FRAMEWORK_SUPPORT_PERSONALIZED_DATA_CORE>TRUE</SEC_FLOATING_FEATURE_FRAMEWORK_SUPPORT_PERSONALIZED_DATA_CORE>\r\n' >> "$FF_TMP"
            printf '    <SEC_FLOATING_FEATURE_FRAMEWORK_SUPPORT_AI_BRIEF_FOR_UT>TRUE</SEC_FLOATING_FEATURE_FRAMEWORK_SUPPORT_AI_BRIEF_FOR_UT>\r\n' >> "$FF_TMP"
            printf '    <SEC_FLOATING_FEATURE_FRAMEWORK_SUPPORT_NOW_BRIEF>TRUE</SEC_FLOATING_FEATURE_FRAMEWORK_SUPPORT_NOW_BRIEF>\r\n' >> "$FF_TMP"
            printf '    <SEC_FLOATING_FEATURE_FRAMEWORK_CONFIG_NOW_NUDGE_VERSION>2</SEC_FLOATING_FEATURE_FRAMEWORK_CONFIG_NOW_NUDGE_VERSION>\r\n' >> "$FF_TMP"
            printf '    <SEC_FLOATING_FEATURE_GENAI_CONFIG_LLM_VERSION>1.70</SEC_FLOATING_FEATURE_GENAI_CONFIG_LLM_VERSION>\r\n' >> "$FF_TMP"
        fi

        if [ "$ENABLE_FANCAM_AUDIO_ERASER" -eq 1 ]; then
            printf '    <SEC_FLOATING_FEATURE_MMFW_SUPPORT_TARGET_TRACKING>TRUE</SEC_FLOATING_FEATURE_MMFW_SUPPORT_TARGET_TRACKING>\r\n' >> "$FF_TMP"
            printf '    <SEC_FLOATING_FEATURE_MMFW_SUPPORT_MEDIA_CONTEXT_ANALYZER>TRUE</SEC_FLOATING_FEATURE_MMFW_SUPPORT_MEDIA_CONTEXT_ANALYZER>\r\n' >> "$FF_TMP"
            printf '    <SEC_FLOATING_FEATURE_MMFW_CONFIG_MEDIA_CONTEXT_ANALYZER_CORE>NPU</SEC_FLOATING_FEATURE_MMFW_CONFIG_MEDIA_CONTEXT_ANALYZER_CORE>\r\n' >> "$FF_TMP"
            printf '    <SEC_FLOATING_FEATURE_AUDIO_CONFIG_MULTISOURCE_SEPARATOR>{FastScanning_6, SourceSeparator_4, Version_1.3.0}</SEC_FLOATING_FEATURE_AUDIO_CONFIG_MULTISOURCE_SEPARATOR>\r\n' >> "$FF_TMP"
        fi

        if [ "$ENABLE_REALTIME_AUDIO_ERASER" -eq 1 ]; then
            if ! grep -E "<SEC_FLOATING_FEATURE_AUDIO_CONFIG_SOUNDALIVE_VERSION>.*voice_boost" "$FF_TMP" >/dev/null 2>&1; then
                sed -i 's|</SEC_FLOATING_FEATURE_AUDIO_CONFIG_SOUNDALIVE_VERSION>|,dvfs_max_45_percent,voice_boost</SEC_FLOATING_FEATURE_AUDIO_CONFIG_SOUNDALIVE_VERSION>|' "$FF_TMP"
            fi
        fi

        if [ "$ENABLE_PHOTO_AMBIENT" -eq 1 ]; then
            sed -i 's|<SEC_FLOATING_FEATURE_GENAI_SUPPORT_TIME_WEATHER_WALLPAPER>[^<]*</SEC_FLOATING_FEATURE_GENAI_SUPPORT_TIME_WEATHER_WALLPAPER>|<SEC_FLOATING_FEATURE_GENAI_SUPPORT_TIME_WEATHER_WALLPAPER>V4</SEC_FLOATING_FEATURE_GENAI_SUPPORT_TIME_WEATHER_WALLPAPER>|g' "$FF_TMP"
            if ! grep -E "<SEC_FLOATING_FEATURE_LOCKSCREEN_CONFIG_WALLPAPER_STYLE>.*GENWEATHER" "$FF_TMP" >/dev/null 2>&1; then
                sed -i 's|</SEC_FLOATING_FEATURE_LOCKSCREEN_CONFIG_WALLPAPER_STYLE>|,GENWEATHER</SEC_FLOATING_FEATURE_LOCKSCREEN_CONFIG_WALLPAPER_STYLE>|' "$FF_TMP"
            fi
        fi

        printf '</SecFloatingFeatureSet>\r\n' >> "$FF_TMP"

        if [ -s "$FF_TMP" ] && grep -q '</SecFloatingFeatureSet>' "$FF_TMP"; then
            mv -f "$FF_TMP" "$FF_OUT"
            chown 0:0 "$FF_OUT"
            chmod 0644 "$FF_OUT"
            chcon u:object_r:system_file:s0 "$FF_OUT" 2>/dev/null || true

            run_ns mkdir -p /dev/s23u_aio_etc
            run_ns mount -t tmpfs -o size=1M,mode=0755 tmpfs /dev/s23u_aio_etc
            if run_ns sh -c '
                cp -f "$1/ff_runtime.xml" /dev/s23u_aio_etc/floating_feature.xml &&
                chown 0:0 /dev/s23u_aio_etc /dev/s23u_aio_etc/floating_feature.xml &&
                chmod 0755 /dev/s23u_aio_etc &&
                chmod 0644 /dev/s23u_aio_etc/floating_feature.xml &&
                chcon u:object_r:system_file:s0 /dev/s23u_aio_etc /dev/s23u_aio_etc/floating_feature.xml
            ' sh "$MODDIR"; then
                run_ns mount -o remount,ro /dev/s23u_aio_etc
                run_ns mount --bind /dev/s23u_aio_etc/floating_feature.xml /system/etc/floating_feature.xml
            else
                umount_all /dev/s23u_aio_etc
            fi
        else
            rm -f "$FF_TMP"
        fi
    fi
fi
