#!/system/bin/sh
# Allow pending jobs to drain. Leave the GMS inactivity watchdog untouched.
set -eu
file='/data/user/0/com.google.android.mosey/files/phenotype/shared/mosey_app_android#com.google.android.mosey.pb'
mode=${1:-apply}
case "$mode" in apply|remove) ;; *) exit 2 ;; esac
i=0
while [ ! -s "$file" ] && [ "$i" -lt 90 ]; do
    sleep 2
    i=$((i + 1))
done
[ -f "$file" ] && [ ! -L "$file" ] || exit 0
grep -aq 'mosey_app_android#com.google.android.mosey ' "$file" || exit 0
# Field 5, name 45789701, int64 value 600000 ms. Respect any upstream override.
record() { printf '\052\016\012\01045789701\020\300\317\044'; }
original=$(sha256sum "$file")
if [ "$mode" = apply ]; then
    if grep -aq 45789701 "$file"; then exit 0; else [ $? -eq 1 ] || exit 1; fi
else
    [ "$(record | sha256sum)" = "$(tail -c 16 "$file" | sha256sum)" ] || exit 0
fi
tmp=$(mktemp "$file.tmp.XXXXXX")
trap 'rm -f "$tmp"' EXIT
cp -p "$file" "$tmp"
if [ "$mode" = apply ]; then
    record >> "$tmp"
else
    truncate -s "$(( $(stat -c %s "$tmp") - 16 ))" "$tmp"
fi
restorecon "$tmp" >/dev/null
[ "$(sha256sum "$file")" = "$original" ] || exit 1
mv -f "$tmp" "$file"
log -t AirDropPort "Mosey receive timeout: $mode"
