#!/system/bin/sh
case "$(uname -r)" in
    6.12.*-android16-*) ;;
    *) abort "Requires Android 16 GKI 6.12 (tested on myron 6.12.69)." ;;
esac
[ -f /vendor_dlkm/lib/modules/qca_cld3_peach_v2.ko ] || abort "Peach v2 driver missing."
ui_print "SM-S9480 firmware and paired QCA/Wonder drivers. Tested on myron only."
set_perm "$MODPATH/bin/ampdu" 0 0 0755
set_perm "$MODPATH/bin/pb_flag_patcher" 0 0 0755
