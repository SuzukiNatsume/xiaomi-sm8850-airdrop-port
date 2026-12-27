#!/system/bin/sh
MODDIR=${0%/*}

# Wait for boot completed
while [ "$(getprop sys.boot_completed)" != "1" ]; do
    sleep 1
done
sleep 3

# 1. Hot-swap qca_cld3_peach_v2.ko ONLY if post-fs-data bind-mount didn't already load it as phy0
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

# 2. Load Google Wonder virtual mac80211 driver + DT/sysctl shim AFTER wlan0 is on phy0
lsmod | grep -q '^wonder ' || insmod "$MODDIR/modules/wonder.ko"
lsmod | grep -q '^wonder_shim ' || insmod "$MODDIR/modules/wonder_shim.ko"

# 3. Grant Google Mosey (Quick Share AirDrop provider) runtime permissions & background whitelist
if pm path com.google.android.mosey >/dev/null 2>&1; then
    for perm in \
        android.permission.ACCESS_FINE_LOCATION \
        android.permission.ACCESS_COARSE_LOCATION \
        android.permission.ACCESS_BACKGROUND_LOCATION \
        android.permission.BLUETOOTH_ADVERTISE \
        android.permission.BLUETOOTH_CONNECT \
        android.permission.BLUETOOTH_SCAN \
        android.permission.NEARBY_WIFI_DEVICES \
        android.permission.POST_NOTIFICATIONS \
        android.permission.READ_CONTACTS \
        android.permission.READ_EXTERNAL_STORAGE; do
        pm grant com.google.android.mosey "$perm" 2>/dev/null
    done
    appops set com.google.android.mosey RUN_IN_BACKGROUND allow 2>/dev/null
    appops set com.google.android.mosey RUN_ANY_IN_BACKGROUND allow 2>/dev/null
    appops set com.google.android.mosey BLUETOOTH_CONNECT allow 2>/dev/null
    appops set com.google.android.mosey POST_NOTIFICATION allow 2>/dev/null
    dumpsys deviceidle whitelist +com.google.android.mosey >/dev/null 2>&1
fi

# 4. Enable GMS Quick Share external provider Phenotype flags (zero GMS hooks, reversible on uninstall)
# Run in background so we can wait for CE storage decryption on lockscreen-protected devices.
(
    PATCHER="$MODDIR/bin/pb_flag_patcher"
    BAKDIR="/data/adb/xiaomi_sm8850_airdrop_port_backup"
    GMS_FLAGS="45704091 45714939 45723015 45835738 45857135 45866762 45879139"
    CE_PB="/data/data/com.google.android.gms/files/phenotype/shared/com.google.android.gms.nearby.pb"
    DE_PB="/data/user_de/0/com.google.android.gms/files/phenotype/shared/com.google.android.gms.nearby.pb"

    if [ -f "$PATCHER" ]; then
        chmod 755 "$PATCHER"
        # Wait up to 180s for user 0 CE storage to decrypt after boot
        n=0
        while [ ! -f "$CE_PB" ] && [ "$n" -lt 90 ]; do
            sleep 2
            n=$((n + 1))
        done

        GMS_CHANGED=0
        for pb in "$CE_PB" "$DE_PB"; do
            if [ -f "$pb" ]; then
                "$PATCHER" apply "$pb" $GMS_FLAGS >/dev/null 2>&1
                rc=$?
                if [ "$rc" = "0" ]; then
                    restorecon "$pb" >/dev/null 2>&1
                    GMS_CHANGED=1
                fi
            fi
        done

        # Clear GMS 26.x compressed shared storage snapshot for com.google.android.gms.nearby (>1KB)
        # so FilePhenotypeFlags falls back to the patched com.google.android.gms.nearby.pb.
        if [ -d /data/data/com.google.android.gms/app_phenotype_shared ]; then
            for f in $(grep -rla "com.google.android.gms.nearby" /data/data/com.google.android.gms/app_phenotype_shared/ 2>/dev/null); do
                [ -f "$f" ] || continue
                sz=$(stat -c %s "$f" 2>/dev/null || echo 0)
                if [ "$sz" -gt 1024 ]; then
                    mkdir -p "$BAKDIR/shared"
                    bn=$(basename "$f")
                    if [ ! -f "$BAKDIR/shared/$bn" ]; then
                        cp -p "$f" "$BAKDIR/shared/$bn"
                        printf '%s\n' "$f" > "$BAKDIR/shared/$bn.path"
                    fi
                    rm -f "$f"
                    GMS_CHANGED=1
                fi
            done
        fi

        if [ "$GMS_CHANGED" = "1" ]; then
            killall com.google.android.gms com.google.android.gms.persistent 2>/dev/null
        fi
    fi
) </dev/null >/dev/null 2>&1 &

# 5. Run Xiaomi DomesticXOsComm AIDL service (for MiShare AirDrop)
(
    while true; do
        LD_LIBRARY_PATH="$MODDIR/xoscomm" "$MODDIR/xoscomm/DomesticXOsComm" >/dev/null 2>&1
        sleep 0.2
    done
) &

# 6. Run Google Mosey AIDL service (for Google Quick Share AirDrop)
(
    while true; do
        /system_ext/bin/mosey_server >/dev/null 2>&1
        sleep 0.2
    done
) &
