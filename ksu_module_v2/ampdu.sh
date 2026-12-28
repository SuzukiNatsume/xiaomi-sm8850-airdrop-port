#!/system/bin/sh
# Only modify a supported Mosey snapshot. No persistent mounts in Play services.
set -eu
umask 077
mod=${0%/*}
root=/data/user/0/com.google.android.gms/app_phenotype_shared
state=/data/adb/xiaomi_sm8850_airdrop_port_backup/ampdu
mode=${1:-apply}
case "$mode" in
    apply)
        chmod 755 "$mod/bin/ampdu"
        mkdir -p "$state" ;;
    remove) [ -d "$state" ] || exit 0 ;;
    *) exit 2 ;;
esac
while [ ! -d /data/user/0/com.google.android.gms/files ] && [ "$(getprop sys.user.0.ce_available 2>/dev/null)" != true ]; do sleep 5; done
hash() { sha256sum "$1" | cut -d ' ' -f1; }
patch_one() (
    file=$1
    [ -f "$file" ] && [ ! -L "$file" ] || exit 0
    key=$(printf '%s' "$file" | sha256sum | cut -d ' ' -f1)
    orig=$(hash "$file")
    tmp=$(mktemp "$file.tmp.XXXXXX")
    trap 'rm -f "$tmp"' EXIT
    cp -p "$file" "$tmp"
    if [ "$mode" = apply ]; then
        if "$mod/bin/ampdu" < "$file" > "$tmp"; then
            new=$(hash "$tmp")
            cat "$file" > "$state/$key.$new"
            [ "$(hash "$state/$key.$new")" = "$orig" ] || exit 1
        else
            exit "$?"
        fi
    else
        [ -f "$state/$key.$orig" ] || exit 0
        cat "$state/$key.$orig" > "$tmp"
    fi
    restorecon "$tmp" >/dev/null
    [ "$(hash "$file")" = "$orig" ] || exit 1
    mv -f "$tmp" "$file"
    log -t AirDropPort "Mosey A-MPDU $mode"
    if [ ! -e /sys/class/net/mosey0 ] && [ ! -e /sys/class/net/wondertap0 ]; then
        killall com.google.android.mosey 2>/dev/null || :
    fi
)
n=0
while :; do
    files=$(grep -ral 'mosey_app_android#com.google.android.mosey ' "$root" 2>/dev/null || :)
    [ -n "$files" ] && break
    [ "$mode" = apply ] && [ "$n" -lt 36 ] || exit 0
    n=$((n+1)); sleep 5
done
for file in $files; do
    case "$file" in "$root"/*/*.pb) ;; *) continue ;; esac
    # Separate process keeps errexit active for all writes.
    (set -e; patch_one "$file") &
    rc=0; wait $! || rc=$?
    case "$rc" in 0|2|3) ;; *) log -t AirDropPort "A-MPDU update failed ($rc)" ;; esac
done
