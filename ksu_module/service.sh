#!/system/bin/sh
MODDIR=${0%/*}

# Wait for boot completed
while [ "$(getprop sys.boot_completed)" != "1" ]; do
    sleep 1
done
sleep 3

# 1. Load Google Wonder virtual mac80211 driver + DT/sysctl shim
lsmod | grep -q '^wonder ' || insmod "$MODDIR/modules/wonder.ko"
lsmod | grep -q '^wonder_shim ' || insmod "$MODDIR/modules/wonder_shim.ko"

# 2. Hot-swap qca_cld3_peach_v2.ko with wondertap-enabled build if needed
if ! grep -q 'wlan_hdd_wondertap_init' /proc/kallsyms 2>/dev/null; then
    WIFI_ON=$(settings get global wifi_on 2>/dev/null)
    svc wifi disable
    sleep 2
    rmmod qca_cld3_peach_v2 2>/dev/null
    insmod "$MODDIR/modules/qca_cld3_peach_v2.ko"
    sleep 2
    if [ "$WIFI_ON" = "1" ] || [ "$WIFI_ON" = "2" ]; then
        svc wifi enable
    fi
fi

# 3. Run DomesticXOsComm AIDL service in a lightweight keep-alive loop
(
    while true; do
        LD_LIBRARY_PATH="$MODDIR/xoscomm" "$MODDIR/xoscomm/DomesticXOsComm" >/dev/null 2>&1
        sleep 0.2
    done
) &
