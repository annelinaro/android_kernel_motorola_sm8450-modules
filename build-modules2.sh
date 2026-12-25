#!/bin/bash
ROOT=$HOME/hiphi-6.6-los
KSRC=$ROOT/kernel
OUT=$KSRC/out
MOD=$ROOT/modules/qcom/opensource
PROG=$ROOT/PROGRESSO-6.6.md
LOG=$ROOT/build-modules.log
FLAGS=(O=$OUT ARCH=arm64 LLVM=1 LLVM_IAS=1 CROSS_COMPILE=aarch64-linux-gnu-)
exec >> $LOG 2>&1
ln -sfn ../modules $KSRC/sm8450-modules
ln -sfn ../modules $KSRC/vendor
echo "## Modulos externos - segunda passada $(date '+%F %T') (ko em kernel/modules/qcom/opensource, contagem corrigida)" >> $PROG
build() {
  local name=$1; local dir=$2; shift 2
  local rel=../modules/qcom/opensource/${dir#$MOD/}
  local outdir=$KSRC/modules/qcom/opensource/${dir#$MOD/}
  echo "- [$name] iniciando $(date '+%T')" >> $PROG
  echo "===== $name ($dir) $(date '+%T') ====="
  if [ -f "$dir/Makefile" ] && grep -q 'KERNEL_SRC' "$dir/Makefile"; then
    make -C "$dir" -j4 KERNEL_SRC=$KSRC M=$rel MSM_ARCH=waipio ROOT_DIR=$ROOT KERNEL_DIR=kernel "$@" "${FLAGS[@]}"
  else
    make -C $KSRC -j4 M=$rel MSM_ARCH=waipio "$@" "${FLAGS[@]}" modules
  fi
  local rc=$?
  local ko=$(find $outdir -name '*.ko' 2>/dev/null | wc -l)
  if [ $rc -eq 0 ]; then echo "- [$name] OK $(date '+%T') - $ko .ko" >> $PROG; echo "===== $name OK $ko ko ====="
  else echo "- [$name] FALHOU rc=$rc $(date '+%T') - $ko .ko" >> $PROG; echo "===== $name FALHOU rc=$rc ====="; fi
}
build wlan-platform $MOD/wlan/platform
build datarmnet-ext-mem $MOD/datarmnet-ext/mem
build securemsm-kernel $MOD/securemsm-kernel
build display-drivers $MOD/display-drivers/msm DISPLAY_ROOT=$MOD/display-drivers
build camera-kernel $MOD/camera-kernel
build bt-kernel $MOD/bt-kernel
build dataipa $MOD/dataipa/drivers/platform/msm
build datarmnet-core $MOD/datarmnet/core
for sub in aps offload shs wlan perf perf_tether; do
  build datarmnet-ext-$sub $MOD/datarmnet-ext/$sub RMNET_CORE_INC_DIR=$MOD/datarmnet/core RMNET_CORE_PATH=$MOD/datarmnet/core
done
build eva-kernel-v1 $MOD/eva-kernel-v1 KCFLAGS="-I$MOD/synx-kernel/msm/synx -I$MOD/synx-kernel/include"
build mm-sys-ubwcp $MOD/mm-sys-kernel/ubwcp
build wlan-qcacld $MOD/wlan/qcacld-3.0 MODNAME=qca6490 DEVNAME=wlan WLAN_CTRL_NAME=wlan DYNAMIC_SINGLE_CHIP=qca6490 CONFIG_QCA_CLD_WLAN_PROFILE=qca6490 WLAN_PROFILE=qca6490 KCFLAGS="-I$MOD/wlan/qca-wifi-host-cmn/hif/src/dispatcher -I$MOD/wlan/platform/inc"
TOTAL=$(find $KSRC/modules/qcom/opensource -name '*.ko' | wc -l)
echo "- TOTAL modulos externos: $TOTAL .ko em kernel/modules/qcom/opensource - fim $(date '+%F %T')" >> $PROG
echo "=== FIM2 total $TOTAL ko ==="
find $KSRC/modules/qcom/opensource -name '*.ko' | sed 's|.*/opensource/||;s|/.*||' | sort | uniq -c
