#!/system/bin/sh
MODDIR=${0%/*}
export PATH="/system/bin:/system/xbin:/vendor/bin:/data/adb/ksu/bin"

chown 0:2000 "$MODDIR/system/bin/audioserver"
chmod 0755 "$MODDIR/system/bin/audioserver"
chcon u:object_r:audioserver_exec:s0 "$MODDIR/system/bin/audioserver"

chown -R 0:0 "$MODDIR/system/lib64"
chmod 0755 "$MODDIR/system/lib64"
chmod 0644 "$MODDIR/system/lib64"/*.so
chcon u:object_r:system_lib_file:s0 "$MODDIR/system/lib64"
chcon u:object_r:system_lib_file:s0 "$MODDIR/system/lib64"/*.so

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

# 1. Stage all audio + FanCam libraries onto read-only tmpfs (/dev/s23u_ae_lib64)
#    and expose them via a single /system/lib64 overlay (survives KSU/ZygiskSU /data/adb unmounts).
if ! run_ns grep -qE " /system/lib64 overlay " /proc/mounts; then
    for f in libveframework.videoeditor.samsung.so libcontextanalyzer_jni.media.samsung.so; do
        umount_all "/system/lib64/$f"
    done

    umount_all /dev/s23u_ae_lib64
    run_ns mkdir -p /dev/s23u_ae_lib64
    run_ns mount -t tmpfs -o size=32M,mode=0755 tmpfs /dev/s23u_ae_lib64

    if run_ns sh -c '
        MOD="$1"
        cp -f "$MOD"/system/lib64/*.so /dev/s23u_ae_lib64/ &&
        for f in libveframework.videoeditor.samsung.so libcontextanalyzer_jni.media.samsung.so; do
            if [ -f "/data/adb/fancam/$f" ]; then
                chmod 0644 "/data/adb/fancam/$f" 2>/dev/null || true
                chcon u:object_r:system_lib_file:s0 "/data/adb/fancam/$f" 2>/dev/null || true
                cp -f "/data/adb/fancam/$f" "/dev/s23u_ae_lib64/$f" || exit 1
            fi
        done &&
        chown 0:0 /dev/s23u_ae_lib64 /dev/s23u_ae_lib64/*.so &&
        chmod 0755 /dev/s23u_ae_lib64 &&
        chmod 0644 /dev/s23u_ae_lib64/*.so &&
        chcon u:object_r:system_lib_file:s0 /dev/s23u_ae_lib64 /dev/s23u_ae_lib64/*.so
    ' sh "$MODDIR"; then
        run_ns mount -o remount,ro /dev/s23u_ae_lib64
        run_ns mount -t overlay overlay -o "ro,lowerdir=/dev/s23u_ae_lib64:/system/lib64" /system/lib64
    fi
fi

# 2. Stage patched S26U audioserver on read-only tmpfs and bind-mount onto /system/bin/audioserver
umount_all /system/bin/audioserver
umount_all /dev/s23u_ae_bin
run_ns mkdir -p /dev/s23u_ae_bin
run_ns mount -t tmpfs -o size=8M,mode=0755 tmpfs /dev/s23u_ae_bin
if run_ns sh -c '
    cp -f "$1/system/bin/audioserver" /dev/s23u_ae_bin/audioserver &&
    chown 0:2000 /dev/s23u_ae_bin /dev/s23u_ae_bin/audioserver &&
    chmod 0755 /dev/s23u_ae_bin /dev/s23u_ae_bin/audioserver &&
    chcon u:object_r:system_file:s0 /dev/s23u_ae_bin &&
    chcon u:object_r:audioserver_exec:s0 /dev/s23u_ae_bin/audioserver
' sh "$MODDIR"; then
    run_ns mount -o remount,ro /dev/s23u_ae_bin
    run_ns mount --bind /dev/s23u_ae_bin/audioserver /system/bin/audioserver
fi

# 3. Dynamically generate ff_runtime.xml and stage on read-only tmpfs (/dev/s23u_ae_etc)
#    so app namespaces also keep MULTISOURCE_SEPARATOR, AI_VERSION=20263, and voice_boost.
FF_SRC="/data/adb/ff_s23.xml"
[ ! -f "$FF_SRC" ] && [ -f /data/local/tmp/ff_s23.xml ] && FF_SRC="/data/local/tmp/ff_s23.xml"
[ ! -f "$FF_SRC" ] && FF_SRC="/system/etc/floating_feature.xml"

if [ -f "$FF_SRC" ]; then
    cp -f "$FF_SRC" "$MODDIR/ff_runtime.xml"
    if ! grep -E "<SEC_FLOATING_FEATURE_AUDIO_CONFIG_SOUNDALIVE_VERSION>.*voice_boost" "$MODDIR/ff_runtime.xml" >/dev/null 2>&1; then
        sed 's|</SEC_FLOATING_FEATURE_AUDIO_CONFIG_SOUNDALIVE_VERSION>|,dvfs_max_45_percent,voice_boost</SEC_FLOATING_FEATURE_AUDIO_CONFIG_SOUNDALIVE_VERSION>|' "$FF_SRC" > "$MODDIR/ff_runtime.xml.tmp"
        mv -f "$MODDIR/ff_runtime.xml.tmp" "$MODDIR/ff_runtime.xml"
    fi
    if [ -s "$MODDIR/ff_runtime.xml" ] && grep -q "<SEC_FLOATING_FEATURE_AUDIO_CONFIG_SOUNDALIVE_VERSION>" "$MODDIR/ff_runtime.xml" && grep -q "voice_boost" "$MODDIR/ff_runtime.xml"; then
        chown 0:0 "$MODDIR/ff_runtime.xml"
        chmod 0644 "$MODDIR/ff_runtime.xml"
        chcon u:object_r:system_file:s0 "$MODDIR/ff_runtime.xml"

        umount_all /system/etc/floating_feature.xml
        umount_all /dev/s23u_ae_etc
        run_ns mkdir -p /dev/s23u_ae_etc
        run_ns mount -t tmpfs -o size=1M,mode=0755 tmpfs /dev/s23u_ae_etc
        if run_ns sh -c '
            cp -f "$1/ff_runtime.xml" /dev/s23u_ae_etc/floating_feature.xml &&
            chown 0:0 /dev/s23u_ae_etc /dev/s23u_ae_etc/floating_feature.xml &&
            chmod 0755 /dev/s23u_ae_etc &&
            chmod 0644 /dev/s23u_ae_etc/floating_feature.xml &&
            chcon u:object_r:system_file:s0 /dev/s23u_ae_etc /dev/s23u_ae_etc/floating_feature.xml
        ' sh "$MODDIR"; then
            run_ns mount -o remount,ro /dev/s23u_ae_etc
            run_ns mount --bind /dev/s23u_ae_etc/floating_feature.xml /system/etc/floating_feature.xml
        fi
    fi
fi
