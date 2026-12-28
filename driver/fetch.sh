#!/bin/bash
# Run in a fresh Linux build directory containing the files from driver/.
set -euo pipefail
cd "$(dirname "$0")"
for path in ack vendor wonder xiaomi; do
    if [[ -e $path ]]; then echo "Already exists: $path" >&2; exit 1; fi
done
git -c http.version=HTTP/1.1 clone --depth 1 -b android16-6.12-2026-03 https://android.googlesource.com/kernel/common ack
test "$(git -C ack rev-parse HEAD)" = b6afec5f7f98d6e85419dca03f3bc518db03bb57
curl --retry 3 -fsSL https://codeload.github.com/lolipuru/android_kernel_xiaomi_sm8850-modules/tar.gz/da005d08671a43fd21593cdc44bdfba7f8a5063e -o modules.tgz
echo '701484f6618198d5e5ac75344faed9a321b8419457f8be83637ea4af742c1158  modules.tgz' | sha256sum -c -
mkdir vendor
tar -xf modules.tgz --strip-components=1 -C vendor
while read -r f; do
    curl --retry 3 -fsSL --create-dirs "https://raw.githubusercontent.com/GrapheneOS/kernel_pixel/403e5e7e8c50cd38dea34329548f319c3dd7060e/private/google-modules/wlan/$f" -o "$f"
done < wonder.files
for f in linux/qcom-iommu-util.h soc/qcom/secure_buffer.h; do
    curl --retry 3 -fsSL --create-dirs "https://raw.githubusercontent.com/lolipuru/android_kernel_xiaomi_sm8850/d347804ff3e54288003c7d5c9481801b2abd2386/include/$f" -o "xiaomi/$f"
done
patch --fuzz=0 -p1 < wonder-612.patch
patch --fuzz=0 -p1 < qca-612.patch
patch --fuzz=0 -p1 < diagnostics.patch
patch --fuzz=0 -p1 < tx-allow.patch
