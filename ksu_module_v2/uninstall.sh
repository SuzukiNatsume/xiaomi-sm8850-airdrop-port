#!/system/bin/sh
MODDIR=${0%/*}
PATCHER="$MODDIR/bin/pb_flag_patcher"
BAKDIR="/data/adb/xiaomi_sm8850_airdrop_port_backup"
CLEANUPDIR="/data/adb/xiaomi_sm8850_airdrop_port_cleanup"
GMS_FLAGS="45704091 45714939 45723015 45835738 45857135 45866762 45879139"
CE_PB="/data/data/com.google.android.gms/files/phenotype/shared/com.google.android.gms.nearby.pb"
DE_PB="/data/user_de/0/com.google.android.gms/files/phenotype/shared/com.google.android.gms.nearby.pb"

# 1. Remove staged OnePlus Peach v2 Wi-Fi firmware & cfg immediately
rm -rf /data/vendor/bdf/peach /data/vendor/bdf/wlan

# 2. Revert DE storage Phenotype flags immediately (accessible at post-fs-data)
if [ -f "$PATCHER" ]; then
    chmod 755 "$PATCHER"
    if [ -f "$DE_PB" ]; then
        "$PATCHER" remove "$DE_PB" $GMS_FLAGS >/dev/null 2>&1
        restorecon "$DE_PB" >/dev/null 2>&1
    fi
    # Stage patcher outside $MODDIR because KernelSU removes $MODDIR right after uninstall.sh returns
    mkdir -p "$CLEANUPDIR"
    cp -f "$PATCHER" "$CLEANUPDIR/pb_flag_patcher"
    chmod 755 "$CLEANUPDIR/pb_flag_patcher"
fi

# 3. Wait in background for user 0 CE storage decryption (post-unlock), then revert CE Phenotype
#    flags, restore backed-up app_phenotype_shared snapshots, clean whitelist, and self-delete.
(
    n=0
    while [ ! -f "$CE_PB" ] && [ "$n" -lt 90 ]; do
        sleep 2
        n=$((n + 1))
    done

    if [ -x "$CLEANUPDIR/pb_flag_patcher" ] && [ -f "$CE_PB" ]; then
        "$CLEANUPDIR/pb_flag_patcher" remove "$CE_PB" $GMS_FLAGS >/dev/null 2>&1
        restorecon "$CE_PB" >/dev/null 2>&1
    fi

    if [ -d "$BAKDIR/shared" ]; then
        for pf in "$BAKDIR/shared"/*.path; do
            [ -f "$pf" ] || continue
            orig=$(cat "$pf" 2>/dev/null)
            src="${pf%.path}"
            if [ -n "$orig" ] && [ -f "$src" ]; then
                mkdir -p "$(dirname "$orig")"
                cp -p "$src" "$orig"
                restorecon "$orig" >/dev/null 2>&1
            fi
        done
    fi

    dumpsys deviceidle whitelist -com.google.android.mosey >/dev/null 2>&1
    killall com.google.android.gms com.google.android.gms.persistent 2>/dev/null

    rm -rf "$BAKDIR" "$CLEANUPDIR"
) </dev/null >/dev/null 2>&1 &
