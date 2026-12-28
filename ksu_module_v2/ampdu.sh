#!/system/bin/sh
# Only modify a supported Mosey snapshot. No persistent mounts in Play services.
set -eu
umask 077
mod=${0%/*}
root=/data/user/0/com.google.android.gms/app_phenotype_shared
state=/data/adb/xiaomi_sm8850_airdrop_port_backup/ampdu
mode=${1:-apply}
settings="$state/radio"
gate=/sys/module/wonder/parameters/tx_allow
mask() {
    case "$1" in 00) echo 0;; 10) echo 1;; 01) echo 2;; 11) echo 3;; esac
}
profile=00
read_profile() {
    if [ -f "$settings" ]; then
        saved=$(cat "$settings")
        case "$saved" in 00|01|10|11) profile=$saved ;; esac
    fi
}
busy() { [ -e /sys/class/net/mosey0 ] || [ -e /sys/class/net/xos0 ] || [ -e /sys/class/net/wondertap0 ]; }
snapshots() { grep -ral 'mosey_app_android#com.google.android.mosey ' "$root" 2>/dev/null || :; }
show_status() {
    read_profile
    actual=--
    for file in $(snapshots); do
        case "$file" in "$root"/*/*.pb) ;; *) continue ;; esac
        if bits=$("$mod/bin/ampdu" inspect < "$file" 2>/dev/null); then
            if [ "$actual" != -- ] && [ "$actual" != "$bits" ]; then actual=--; break; fi
            actual=$bits
        fi
    done
    case "$(cat "$gate" 2>/dev/null || :)" in
        0) radio=00;; 1) radio=10;; 2) radio=01;; 3) radio=11;; *) radio=--;;
    esac
    echo "$profile $actual $radio"
}
case "$mode" in
    status) show_status; exit 0 ;;
    mask) read_profile; mask "$profile"; exit 0 ;;
    apply|set)
        chmod 755 "$mod/bin/ampdu"
        mkdir -p "$state"
        if [ "$mode" = set ]; then
            case "${2:-}" in 00|01|10|11) profile=$2 ;; *) exit 2 ;; esac
            if busy; then echo BUSY; exit 0; fi
            printf '%s\n' "$profile" > "$settings.$$"
            mv -f "$settings.$$" "$settings"
        else
            read_profile
        fi
        if [ -e "$gate" ]; then
            mask "$profile" > "$gate"
        fi ;;
    remove) [ -d "$state" ] || exit 0 ;;
    *) exit 2 ;;
esac
while [ "$mode" != set ] && [ ! -d /data/user/0/com.google.android.gms/files ] && [ "$(getprop sys.user.0.ce_available 2>/dev/null)" != true ]; do sleep 5; done
snapshot_digest() { sha256sum "$1" | cut -d ' ' -f1; }
patch_one() (
    file=$1
    [ -f "$file" ] && [ ! -L "$file" ] || exit 0
    key=$(printf '%s' "$file" | sha256sum | cut -d ' ' -f1)
    orig=$(snapshot_digest "$file")
    [ "${#orig}" = 64 ] && [ "${#key}" = 64 ] || exit 1
    tmp=$(mktemp "$file.tmp.XXXXXX")
    trap 'rm -f "$tmp"' EXIT
    cp -p "$file" "$tmp"
    # Android mksh aliases "hash" to "alias -t". Older backups may have
    # an empty digest suffix. Recover one only if replay matches exactly.
    legacy="$state/$key."
    if [ -f "$legacy" ] && [ ! -f "$state/$key.$orig" ] &&
       "$mod/bin/ampdu" < "$legacy" > "$tmp" && cmp -s "$tmp" "$file"; then
        cp "$legacy" "$state/$key.$orig"
    fi
    if [ "$mode" != remove ]; then
        # Switching profiles must not lose the original Play services snapshot.
        base="$file"
        if [ -f "$state/$key.$orig" ]; then base="$state/$key.$orig"; fi
        if "$mod/bin/ampdu" "$profile" < "$base" > "$tmp"; then
            new=$(snapshot_digest "$tmp")
            [ "$new" != "$orig" ] || exit 3
            cat "$base" > "$state/$key.$new.tmp"
            cmp "$state/$key.$new.tmp" "$base" || exit 1
            mv -f "$state/$key.$new.tmp" "$state/$key.$new"
        else
            exit "$?"
        fi
    else
        [ -f "$state/$key.$orig" ] || exit 0
        cat "$state/$key.$orig" > "$tmp"
    fi
    restorecon "$tmp" >/dev/null 2>&1
    [ "$(snapshot_digest "$file")" = "$orig" ] || exit 1
    mv -f "$tmp" "$file"
    log -t AirDropPort "Mosey TX profile $profile $mode"
    if [ ! -e /sys/class/net/mosey0 ] && [ ! -e /sys/class/net/wondertap0 ]; then
        killall com.google.android.mosey 2>/dev/null || :
    fi
)
n=0
while :; do
    files=$(snapshots)
    [ -n "$files" ] && break
    [ "$mode" = apply ] && [ "$n" -lt 36 ] || break
    n=$((n+1)); sleep 5
done
read_profile
for file in $files; do
    case "$file" in "$root"/*/*.pb) ;; *) continue ;; esac
    # Separate process keeps errexit active for all writes.
    (set -e; patch_one "$file") &
    rc=0; wait $! || rc=$?
    case "$rc" in 0|2|3) ;; *) log -t AirDropPort "A-MPDU update failed ($rc)" ;; esac
done
if [ "$mode" = set ]; then show_status; fi
