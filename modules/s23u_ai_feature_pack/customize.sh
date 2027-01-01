#!/system/bin/sh
ui_print "- Installing S23 Ultra AI Feature Pack (All-in-One v2.3)..."

# 1. Preserve existing user feature toggles, or write defaults
CONF="/data/adb/s23u_aio.conf"
if [ ! -f "$CONF" ]; then
    ui_print "- Creating default config -> $CONF"
    cat > "$CONF" <<'EOF'
# S23 Ultra AI Feature Pack configuration (1=enabled, 0=disabled)
ENABLE_NOW_BRIEF=1
ENABLE_FANCAM_AUDIO_ERASER=1
ENABLE_REALTIME_AUDIO_ERASER=1
ENABLE_PHOTO_AMBIENT=1
INSTALL_BUNDLED_APKS=1
INSTALL_COMPANION_APKS=1
EOF
    chmod 0644 "$CONF"
else
    ui_print "- Preserving existing config at $CONF"
fi

# 2. Disable conflicting legacy standalone modules / post-fs-data.d hooks
for old_mod in s23u_audio_eraser floating_feature; do
    if [ -d "/data/adb/modules/$old_mod" ] && [ ! -f "/data/adb/modules/$old_mod/disable" ]; then
        touch "/data/adb/modules/$old_mod/disable"
        ui_print "- Disabled legacy standalone module: $old_mod"
    fi
done
if [ -f /data/adb/post-fs-data.d/99_z_fancam_audioeraser.sh ]; then
    rm -f /data/adb/post-fs-data.d/99_z_fancam_audioeraser.sh
    ui_print "- Removed legacy /data/adb/post-fs-data.d/99_z_fancam_audioeraser.sh"
fi

# 3. Stage FanCam / Audio Eraser runtime libraries & models
mkdir -p /data/adb/fancam /data/local/tmp/mca/models /data/sbs

if [ -d "$MODPATH/payload/fancam" ]; then
    ui_print "- Syncing patched FanCam bind libraries -> /data/adb/fancam/"
    cp -f "$MODPATH/payload/fancam/"*.so /data/adb/fancam/ 2>/dev/null || true
    set_perm_recursive /data/adb/fancam 0 0 0755 0644 u:object_r:system_lib_file:s0
fi

if [ -d "$MODPATH/payload/mca" ]; then
    ui_print "- Installing MCA & SNAP-to-TFLite bridge -> /data/local/tmp/mca/"
    cp -f "$MODPATH/payload/mca/"*.so /data/local/tmp/mca/ 2>/dev/null || true
    for dlc in Locator.dlc Reid.dlc Detection.dlc Pose.dlc Keyword.dlc; do
        printf 'SNAPTFL_PLACEHLD' > "/data/local/tmp/mca/models/$dlc"
    done
    set_perm_recursive /data/local/tmp/mca 0 0 0755 0755 u:object_r:system_file:s0
    set_perm_recursive /data/local/tmp/mca/models 0 0 0755 0644 u:object_r:system_file:s0
fi

if [ -d "$MODPATH/payload/sbs" ]; then
    ui_print "- Installing Audio Eraser TFLite/Sorione models -> /data/sbs/"
    cp -f "$MODPATH/payload/sbs/"* /data/sbs/ 2>/dev/null || true
    set_perm_recursive /data/sbs 0 0 0755 0644 u:object_r:system_file:s0
fi

# 4. Permissions for module binaries and scripts
[ -d "$MODPATH/payload/c2pa" ] && set_perm_recursive "$MODPATH/payload/c2pa" 0 0 0755 0644 u:object_r:system_lib_file:s0
[ -d "$MODPATH/payload/audio/lib64" ] && set_perm_recursive "$MODPATH/payload/audio/lib64" 0 0 0755 0644 u:object_r:system_lib_file:s0
[ -f "$MODPATH/payload/audio/bin/audioserver" ] && set_perm "$MODPATH/payload/audio/bin/audioserver" 0 2000 0755 u:object_r:audioserver_exec:s0
for sh_f in post-fs-data.sh service.sh action.sh uninstall.sh; do
    [ -f "$MODPATH/$sh_f" ] && set_perm "$MODPATH/$sh_f" 0 0 0755
done

ui_print "- CorePatch 4.9 in Vector/LSPosed is required for One UI 9 APKs & GenUIBridge."
ui_print "- Optional companion APKs folder: /sdcard/Download/S23U_AI_Pack_APKs/"
ui_print "- Done! Reboot to activate all features."
