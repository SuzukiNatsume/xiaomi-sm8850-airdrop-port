#!/bin/bash
set -eu
cd "$(dirname "$0")"
base=$PWD
export HOSTCFLAGS="-I$PWD/host/usr/include" HOSTLDFLAGS="-L$PWD/host/usr/lib/x86_64-linux-gnu"
export PATH=$PWD/clang19/bin:/usr/bin:/bin ARCH=arm64 LLVM=1
export LOCALVERSION=""
export KBUILD_GENDWARFKSYMS_STABLE=1
q=$PWD/vendor/qcom/opensource/wlan/qcacld-3.0
k=(make -C "$PWD/ack" O="$PWD/out_stable" -j14)
case "$1" in
prep)
mkdir -p out_stable
python3 stablelists.py
echo -n -android16-6 > out_stable/localversion
cp stock/myron.config out_stable/.config
ack/scripts/config --file out_stable/.config -d LOCALVERSION_AUTO
"${k[@]}" olddefconfig
"${k[@]}" modules_prepare
;;
kernel) "${k[@]}" modpost ;;
wonder)
"${k[@]}" KBUILD_EXTRA_SYMBOLS="$base/vendor.symvers" M="$PWD/wonder" EXTRA_CFLAGS="-DCONFIG_WONDER_SUPPORT=1 -DCONFIG_WONDER_RX_FILTER_SUPPORT=1 -DCONFIG_NL80211_TESTMODE=1 -I$base/wonder/include -I$base/wonder" "${2:-wonder.o}"
;;
qca)
"${k[@]}" KBUILD_EXTRA_SYMBOLS="$base/vendor.symvers" M="$q" WLAN_ROOT="$q" MODNAME=qca_cld3_peach_v2 WLAN_CTRL_NAME=wlan WLAN_PROFILE=canoe_gki_peach-v2 CONFIG_CNSS_HW_SECURE_DISABLE=y QCA_WIFI_FTM_NL80211=y CONFIG_NL80211_TESTMODE=y CONFIG_QCA_CLD_WLAN=m DATA_IPA_INC="$base/vendor/qcom/opensource/dataipa/drivers/platform/msm/include" EXTRA_CFLAGS="-I$base/vendor/qcom/opensource/dataipa/drivers/platform/msm/include -I$base/vendor/qcom/opensource/dataipa/drivers/platform/msm/include/uapi -I$base/wonder/include -I$base/vendor/qcom/opensource/wlan/platform/inc -DCONFIG_NL80211_TESTMODE=1 -DCONFIG_WONDER_SUPPORT=1 -Wno-error=enum-compare -Wno-error=missing-prototypes -I$base/xiaomi -DCONFIG_QCOM_IOMMU_UTIL_MODULE=1 -DCONFIG_ARM_SMMU_MODULE=1 -DIPA_OPT_WIFI_DP_CTRL=1 -DIPA_OPT_WIFI_DP_LOGGING=1 -DIPA_WDI3_PENDING_BUFF_REPORT=1 -DCONFIG_IPA3=1 -DCONFIG_CNSS2=1 -DCONFIG_CNSS2_QMI=1" "${2:-qca_cld3_peach_v2.o}"
;;
*) echo "Usage: bash build.sh prep|kernel|wonder|qca [modules]" >&2; exit 2 ;;
esac
