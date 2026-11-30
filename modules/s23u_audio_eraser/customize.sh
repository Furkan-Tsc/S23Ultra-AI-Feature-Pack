#!/system/bin/sh
ui_print "- Installing S23 Ultra Real-Time Audio Eraser (One UI 8.5)..."
set_perm_recursive "$MODPATH/system/lib64" 0 0 0755 0644
set_perm "$MODPATH/system/bin/audioserver" 0 2000 0755
set_perm "$MODPATH/post-fs-data.sh" 0 0 0755
set_perm "$MODPATH/uninstall.sh" 0 0 0755
ui_print "- Permissions configured. Done."
