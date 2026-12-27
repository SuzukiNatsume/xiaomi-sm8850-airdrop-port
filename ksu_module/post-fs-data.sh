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

# Prepare xoscomm runtime symlinks
chmod 755 "$MODDIR/xoscomm/DomesticXOsComm"
ln -sf /vendor/lib64/libnl.so "$MODDIR/xoscomm/libnl.so"
ln -sf /vendor/lib64/libpcap.so "$MODDIR/xoscomm/libpcap.so"
