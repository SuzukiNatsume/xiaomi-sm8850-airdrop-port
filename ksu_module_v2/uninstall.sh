#!/system/bin/sh
MODDIR=${0%/*}
PATCHER="$MODDIR/bin/pb_flag_patcher"
BAKDIR="/data/adb/xiaomi_sm8850_airdrop_port_backup"
CLEANUPDIR="/data/adb/xiaomi_sm8850_airdrop_port_cleanup"
GMS_FLAGS="45704091 45714939 45723015 45835738 45857135 45866762 45879139"
CE_PB="/data/data/com.google.android.gms/files/phenotype/shared/com.google.android.gms.nearby.pb"
DE_PB="/data/user_de/0/com.google.android.gms/files/phenotype/shared/com.google.android.gms.nearby.pb"

# 1. Only remove known module files. Preserve unrelated board data.
for f in amss20.bin aux_ucode20.elf phy_ucode20.elf Data20.msc; do
    dst=/data/vendor/bdf/peach/$f
    [ -f "$dst" ] || continue
    if cmp -s "$dst" "$MODDIR/firmware/$f"; then
        rm -f "$dst"
    else
        case "$(sha256sum "$dst" | cut -d ' ' -f1)" in
            cb2373ac32c747f9289d72bfcc3f40dee0ebf27f637063d8b42014896d072df0|93cdf2b46aaa84252603ac1f1dc5a835682dfc0c3776d32a03f41622a5f561d1|c96d7135b8f7fc66bacb0f6b5214e7cea8cead5028d81652053c1ce3975be60e) rm -f "$dst" ;;
        esac
    fi
done
cfg=/data/vendor/bdf/wlan/WCNSS_qcom_cfg.ini
cmp -s "$cfg" /vendor/etc/wifi/peach_v2/WCNSS_qcom_cfg.ini && rm -f "$cfg"

# 2. Revert DE storage Phenotype flags immediately (accessible at post-fs-data)
if [ -f "$PATCHER" ]; then
    chmod 755 "$PATCHER"
    if [ -f "$DE_PB" ]; then
        "$PATCHER" remove "$DE_PB" $GMS_FLAGS >/dev/null 2>&1
        restorecon "$DE_PB" >/dev/null 2>&1
    fi
    # Stage patcher outside $MODDIR because KernelSU removes $MODDIR right after uninstall.sh returns
    mkdir -p "$CLEANUPDIR/bin"
    cp -f "$MODDIR/bin/ampdu" "$CLEANUPDIR/bin/ampdu"
    chmod 755 "$CLEANUPDIR/bin/ampdu"
    cp -f "$MODDIR/ampdu.sh" "$CLEANUPDIR/ampdu.sh"
    cp -f "$MODDIR/mosey-timeout.sh" "$CLEANUPDIR/mosey-timeout.sh"
    cp -f "$PATCHER" "$CLEANUPDIR/pb_flag_patcher"
    chmod 755 "$CLEANUPDIR/pb_flag_patcher"
fi

# 3. Wait in background for user 0 CE storage decryption (post-unlock), then revert CE Phenotype
#    flags, restore backed-up app_phenotype_shared snapshots, clean whitelist, and self-delete.
(
    /system/bin/sh "$CLEANUPDIR/ampdu.sh" remove
    if [ -f "$CLEANUPDIR/mosey-timeout.sh" ]; then
        /system/bin/sh "$CLEANUPDIR/mosey-timeout.sh" remove &
        mosey_cleanup=$!
    fi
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

    if [ -n "$mosey_cleanup" ]; then wait "$mosey_cleanup"; fi
    rm -rf "$BAKDIR" "$CLEANUPDIR"
) </dev/null >/dev/null 2>&1 &
