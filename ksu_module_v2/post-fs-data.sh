#!/system/bin/sh
MODDIR=${0%/*}

# Stage OnePlus 15 Peach v2 Wi-Fi firmware (WLAN.GNG.2.0-01536) and WCNSS_qcom_cfg.ini
mkdir -p /data/vendor/bdf/peach /data/vendor/bdf/wlan
for f in amss20.bin phy_ucode20.elf aux_ucode20.elf Data20.msc; do
    if [ ! -f "/data/vendor/bdf/peach/$f" ]; then
        cp "$MODDIR/firmware/$f" "/data/vendor/bdf/peach/$f"
    fi
done
if [ ! -f "/data/vendor/bdf/wlan/WCNSS_qcom_cfg.ini" ]; then
    cp /vendor/etc/wifi/peach_v2/WCNSS_qcom_cfg.ini /data/vendor/bdf/wlan/WCNSS_qcom_cfg.ini
fi
chmod 644 /data/vendor/bdf/peach/* /data/vendor/bdf/wlan/WCNSS_qcom_cfg.ini 2>/dev/null
chcon -R u:object_r:vendor_firmware_file:s0 /data/vendor/bdf/peach /data/vendor/bdf/wlan 2>/dev/null

# Prepare xoscomm runtime libraries (copy real files under /data so Android linker namespace permits dlopen)
chmod 755 "$MODDIR/xoscomm/DomesticXOsComm"
chmod 755 "$MODDIR/system/system_ext/bin/mosey_server"
rm -f "$MODDIR/xoscomm/libnl.so" "$MODDIR/xoscomm/libpcap.so"
cp -f /vendor/lib64/libnl.so "$MODDIR/xoscomm/libnl.so"
cp -f /vendor/lib64/libpcap.so "$MODDIR/xoscomm/libpcap.so"
chmod 644 "$MODDIR/xoscomm/libnl.so" "$MODDIR/xoscomm/libpcap.so"

# Swap qca_cld3_peach_v2.ko asynchronously BEFORE zygote/system_server/Nl80211Native start,
# without blocking post-fs-data (so NoMount mounts /system_ext/etc/vintf/manifest/manifest_mosey.xml
# before servicemanager caches the VINTF manifest).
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
            insmod "$MODDIR/modules/qca_cld3_peach_v2.ko"
        ) </dev/null >/dev/null 2>&1 &
    fi
fi
