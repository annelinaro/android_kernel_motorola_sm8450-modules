#!/bin/bash
ROOT=$HOME/hiphi-6.6-los; KSRC=$ROOT/kernel; OUT=$KSRC/out; MOD=$ROOT/modules/qcom/opensource
PROG=$ROOT/PROGRESSO-6.6.md; LOG=$ROOT/build-modules.log
FLAGS=(O=$OUT ARCH=arm64 LLVM=1 LLVM_IAS=1 CROSS_COMPILE=aarch64-linux-gnu-)
exec >> $LOG 2>&1
echo "## Modulos externos - quarta passada wlan/touch $(date '+%F %T')" >> $PROG
build() {
  local name=$1; local dir=$2; shift 2
  local rel=../modules/qcom/opensource/${dir#$MOD/}
  local outdir=$KSRC/modules/qcom/opensource/${dir#$MOD/}
  echo "- [$name] iniciando $(date '+%T')" >> $PROG; echo "===== $name ($dir) $(date '+%T') ====="
  if [ -f "$dir/Makefile" ] && grep -q 'KERNEL_SRC' "$dir/Makefile"; then
    make -C "$dir" -j4 KERNEL_SRC=$KSRC M=$rel MSM_ARCH=waipio ROOT_DIR=$ROOT KERNEL_DIR=kernel "$@" "${FLAGS[@]}"
  else make -C $KSRC -j4 M=$rel MSM_ARCH=waipio "$@" "${FLAGS[@]}" modules; fi
  local rc=$?; local ko=$(find $outdir -name '*.ko' 2>/dev/null | wc -l)
  if [ $rc -eq 0 ]; then echo "- [$name] OK $(date '+%T') - $ko .ko" >> $PROG; else echo "- [$name] FALHOU rc=$rc $(date '+%T') - $ko .ko" >> $PROG; fi
  echo "===== $name rc=$rc $ko ko ====="
  ls -lh $outdir/*.ko $outdir/*/*.ko 2>/dev/null
}
build wlan-platform $MOD/wlan/platform CONFIG_CNSS2=m CONFIG_CNSS2_QMI=y CONFIG_CNSS2_DEBUG=y CONFIG_CNSS2_SSR_DRIVER_DUMP=y CONFIG_CNSS2_SMMU_DB_SUPPORT=y CONFIG_CNSS_GENL=m CONFIG_WCNSS_MEM_PRE_ALLOC=m CONFIG_CNSS_UTILS=m CONFIG_CNSS_QMI_SVC=m CONFIG_CNSS_PLAT_IPC_QMI_SVC=m CONFIG_CNSS_OUT_OF_TREE=y CONFIG_BUS_AUTO_SUSPEND=y KCFLAGS="-I$ROOT/extra-include -I$MOD/wlan/platform/inc"
build bt-kernel $MOD/bt-kernel CONFIG_MSM_BT_POWER=m CONFIG_I2C_RTC6226_QCA=m CONFIG_BTFM_SLIM=m CONFIG_FMD_ENABLE=y KCFLAGS="-I$ROOT/extra-include -I$MOD/wlan/platform/inc"
build touch-goodix $MOD/touch-drivers CONFIG_TOUCHSCREEN_GOODIX_BRL=y CONFIG_TOUCH_FOCALTECH=n CONFIG_TOUCHSCREEN_SYNAPTICS_DSX=n CONFIG_TOUCHSCREEN_NT36XXX_I2C=n CONFIG_ARCH_WAIPIO=y
build wlan-qcacld $MOD/wlan/qcacld-3.0 MODNAME=qca6490 DEVNAME=wlan WLAN_CTRL_NAME=wlan DYNAMIC_SINGLE_CHIP=qca6490 WLAN_PROFILE=qca6490 CONFIG_QCA_CLD_WLAN_PROFILE=waipio_gki_qca6490 KCFLAGS="-I$ROOT/extra-include -I$MOD/wlan/platform/inc"
TOTAL=$(find $KSRC/modules/qcom/opensource -name '*.ko' | wc -l)
echo "- TOTAL modulos externos: $TOTAL .ko - fim $(date '+%F %T')" >> $PROG
echo "=== FIM4 total $TOTAL ==="
