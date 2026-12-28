#!/system/bin/sh
MODDIR=${0%/*}

# Add the HAL before the system caches framework declarations. Use the
# device's own framework manifest and add only the packaged HAL element.
(
    set -e
    base=/system_ext/etc/vintf/manifest.xml
    extra="$MODDIR/manifest_mosey.xml"
    merged="$MODDIR/framework-merged.xml"
    [ -f "$base" ] && [ -f "$extra" ] || exit 1
    if grep -qs 'com.google.android.moseyservice' "$base" /system_ext/etc/vintf/manifest/*.xml; then exit 0; fi
    grep -q '<manifest .*type="framework"' "$base" || exit 1
    awk 'NR==FNR {if (/<hal /) emit=1; if (emit) hal=hal $0 "\n"; if (/<\/hal>/) emit=0; next}
         /^[[:space:]]*<\/manifest>[[:space:]]*$/ {printf "%s", hal; closed++}
         {print}
         END {if (closed!=1 || emit || !hal) exit 1}' "$extra" "$base" > "$merged" || exit 1
    chmod 644 "$merged"
    chcon u:object_r:system_file:s0 "$merged" || exit 1
    mount --bind "$merged" "$base"
) || log -t AirDropPort "Framework manifest setup failed"

# Overlay the three SM-S9480 images even on upgrades. Leave board data intact.
fw=/data/vendor/bdf/peach
mkdir -p "$fw" /data/vendor/bdf/wlan || exit 1
for f in amss20.bin phy_ucode20.elf aux_ucode20.elf Data20.msc; do
    src="$MODDIR/firmware/$f"
    dst="$fw/$f"
    if [ ! -e "$dst" ]; then
        cp "$src" "$dst" || exit 1
        chmod 644 "$dst"
        chcon u:object_r:vendor_firmware_file:s0 "$dst"
    elif [ "$f" != Data20.msc ]; then
        chmod 644 "$src"
        chcon u:object_r:vendor_firmware_file:s0 "$src" || exit 1
        mount --bind "$src" "$dst" || exit 1
    fi
done
cfg=/data/vendor/bdf/wlan/WCNSS_qcom_cfg.ini
if [ ! -f "$cfg" ]; then
    cp /vendor/etc/wifi/peach_v2/WCNSS_qcom_cfg.ini "$cfg"
    chmod 644 "$cfg"
    chcon u:object_r:vendor_firmware_file:s0 "$cfg"
fi

# Prepare xoscomm runtime libraries (copy real files under /data so Android linker namespace permits dlopen)
chmod 755 "$MODDIR/xoscomm/DomesticXOsComm"
chmod 755 "$MODDIR/system/system_ext/bin/mosey_server"
rm -f "$MODDIR/xoscomm/libnl.so" "$MODDIR/xoscomm/libpcap.so"
cp -f /vendor/lib64/libnl.so "$MODDIR/xoscomm/libnl.so"
cp -f /vendor/lib64/libpcap.so "$MODDIR/xoscomm/libpcap.so"
chmod 644 "$MODDIR/xoscomm/libnl.so" "$MODDIR/xoscomm/libpcap.so"

# Swap the Wi-Fi driver without blocking Android startup.
if [ -f "$MODDIR/modules/qca_cld3_peach_v2.ko" ]; then
    chmod 644 "$MODDIR/modules/qca_cld3_peach_v2.ko"
    chcon u:object_r:vendor_file:s0 "$MODDIR/modules/qca_cld3_peach_v2.ko" 2>/dev/null
    if [ -f /vendor_dlkm/lib/modules/qca_cld3_peach_v2.ko ]; then
        mount --bind "$MODDIR/modules/qca_cld3_peach_v2.ko" /vendor_dlkm/lib/modules/qca_cld3_peach_v2.ko
    fi
    if ! grep -q 'wlan_hdd_wondertap_init' /proc/kallsyms 2>/dev/null; then
        (
            sleep 1
            rmmod qca_cld3_peach_v2 2>/dev/null
            if ! insmod "$MODDIR/modules/qca_cld3_peach_v2.ko" && [ ! -d /sys/module/qca_cld3_peach_v2 ]; then
                umount /vendor_dlkm/lib/modules/qca_cld3_peach_v2.ko && insmod /vendor_dlkm/lib/modules/qca_cld3_peach_v2.ko
            fi
        ) </dev/null >/dev/null 2>&1 &
    fi
fi
