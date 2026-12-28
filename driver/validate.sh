#!/bin/bash
set -eu
cd "$(dirname "$0")"
q=$PWD/vendor/qcom/opensource/wlan/qcacld-3.0
mkdir -p candidate
for f in wonder/wonder.ko "$q/qca_cld3_peach_v2.ko"; do
  clang19/bin/llvm-strip --strip-debug "$f" -o candidate/$(basename "$f")
done
python3 verify_pair.py stock candidate --abi ack/gki/aarch64/abi.stg
python3 check_ops.py stock candidate
sha256sum candidate/*.ko
