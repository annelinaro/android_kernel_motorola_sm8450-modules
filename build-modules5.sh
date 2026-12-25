#!/bin/bash
ROOT=$HOME/hiphi-6.6-los; KSRC=$ROOT/kernel; OUT=$KSRC/out; MOD=$ROOT/modules/qcom/opensource
PROG=$ROOT/PROGRESSO-6.6.md; LOG=$ROOT/build-modules.log
FLAGS=(O=$OUT ARCH=arm64 LLVM=1 LLVM_IAS=1 CROSS_COMPILE=aarch64-linux-gnu-)
exec >> $LOG 2>&1
echo "## Modulos externos - quinta passada touch-qts/qcacld $(date '+%F %T')" >> $PROG
build() {
  local name=$1; local dir=$2; shift 2
  local rel=../modules/qcom/opensource/${dir#$MOD/}
  local outdir=$KSRC/modules/qcom/opensource/${dir#$MOD/}
  echo "- [$name] iniciando $(date '+%T')" >> $PROG; echo "===== $name ($dir) $(date '+%T') ====="
  make -C "$dir" -j4 KERNEL_SRC=$KSRC M=$rel MSM_ARCH=waipio ROOT_DIR=$ROOT KERNEL_DIR=kernel "$@" "${FLAGS[@]}"
  local rc=$?; local ko=$(find $outdir -maxdepth 2 -name '*.ko' 2>/dev/null | wc -l)
  if [ $rc -eq 0 ]; then echo "- [$name] OK $(date '+%T') - $ko .ko" >> $PROG; else echo "- [$name] FALHOU rc=$rc $(date '+%T') - $ko .ko" >> $PROG; fi
  echo "===== $name rc=$rc $ko ko ====="; ls -lh $outdir/*.ko 2>/dev/null
}
build touch-goodix $MOD/touch-drivers CONFIG_TOUCHSCREEN_GOODIX_BRL=y CONFIG_QTS_ENABLE=y CONFIG_TOUCH_FOCALTECH=n CONFIG_TOUCHSCREEN_SYNAPTICS_DSX=n CONFIG_TOUCHSCREEN_NT36XXX_I2C=n CONFIG_ARCH_WAIPIO=y
build wlan-qcacld $MOD/wlan/qcacld-3.0 MODNAME=qca6490 DEVNAME=wlan WLAN_CTRL_NAME=wlan DYNAMIC_SINGLE_CHIP=qca6490 WLAN_PROFILE=qca6490 CONFIG_QCA_CLD_WLAN_PROFILE=waipio_gki_qca6490 CONFIG_ATH_PROCFS_DIAG_SUPPORT=y KBUILD_EXTRA_SYMBOLS=$ROOT/kernel/modules/qcom/opensource/dataipa/drivers/platform/msm/Module.symvers KBUILD_EXTRA_SYMBOLS+=$ROOT/kernel/modules/qcom/opensource/wlan/platform/Module.symvers KCFLAGS="-I$ROOT/extra-include -I$MOD/wlan/platform/inc"
TOTAL=$(find $KSRC/modules/qcom/opensource -name '*.ko' | wc -l)
echo "- TOTAL modulos externos: $TOTAL .ko - fim $(date '+%F %T')" >> $PROG
echo "=== FIM5 total $TOTAL ==="
