#!/system/bin/sh
MODDIR=${0%/*}
rm -rf /data/local/tmp/mca /data/sbs /data/adb/fancam
rm -f /data/adb/s23u_aio.conf /data/adb/post-fs-data.d/99_z_fancam_audioeraser.sh
rm -f "$MODDIR/ff_runtime.xml" "$MODDIR/ff_runtime.xml.tmp" "$MODDIR/.installed_apks" "$MODDIR/status.log"
