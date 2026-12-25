#!/bin/bash
ROOT=$HOME/hiphi-6.6-los
KSRC=$ROOT/kernel
OUT=$KSRC/out
MOD=$ROOT/modules/qcom/opensource
PROG=$ROOT/PROGRESSO-6.6.md
LOG=$ROOT/build-modules.log
FLAGS=(O=$OUT ARCH=arm64 LLVM=1 LLVM_IAS=1 CROSS_COMPILE=aarch64-linux-gnu-)
exec >> $LOG 2>&1
echo "=== build modulos externos sm8450 6.6 inicio $(date '+%F %T') ==="
{
echo ""
echo "## Modulos externos sm8450 6.6 - build $(date '+%F %T')"
echo "Log: tail -f ~/hiphi-6.6-los/build-modules.log"
echo "Progresso: watch -d -n 2 cat ~/hiphi-6.6-los/PROGRESSO-6.6.md"
} >> $PROG

build() {
  local name=$1; local dir=$2; shift 2
  local rel=../modules/qcom/opensource/${dir#$MOD/}
  echo "- [$name] iniciando $(date '+%T')" >> $PROG
  echo "===== $name ($dir) $(date '+%T') ====="
  local before=$(find $dir -name '*.ko' 2>/dev/null | wc -l)
  if [ -f "$dir/Makefile" ] && grep -q 'KERNEL_SRC' "$dir/Makefile"; then
    make -C "$dir" -j4 KERNEL_SRC=$KSRC M=$rel MSM_ARCH=waipio ROOT_DIR=$ROOT KERNEL_DIR=kernel "$@" "${FLAGS[@]}"
  else
    make -C $KSRC -j4 M=$rel MSM_ARCH=waipio "$@" "${FLAGS[@]}" modules
  fi
  local rc=$?
  local ko=$(find $dir -name '*.ko' 2>/dev/null | wc -l)
  if [ $rc -eq 0 ]; then
    echo "- [$name] OK $(date '+%T') - $ko .ko" >> $PROG
    echo "===== $name OK $ko ko ====="
  else
    echo "- [$name] FALHOU rc=$rc $(date '+%T') - $ko .ko (ver build-modules.log)" >> $PROG
    echo "===== $name FALHOU rc=$rc ====="
  fi
}

build mmrm-driver $MOD/mmrm-driver
build securemsm-kernel $MOD/securemsm-kernel
build synx-kernel $MOD/synx-kernel
build synx-kernel-v1 $MOD/synx-kernel-v1
build mm-sync_fence $MOD/mm-drivers/sync_fence
build mm-msm_ext_display $MOD/mm-drivers/msm_ext_display
build mm-hw_fence $MOD/mm-drivers/hw_fence
build display-drivers $MOD/display-drivers/msm DISPLAY_ROOT=$MOD/display-drivers
build camera-kernel $MOD/camera-kernel
build video-driver $MOD/video-driver
build eva-kernel-v1 $MOD/eva-kernel-v1
build audio-kernel $MOD/audio-kernel AUDIO_ROOT=$MOD/audio-kernel MODNAME=audio
build graphics-kernel $MOD/graphics-kernel
build dsp-kernel $MOD/dsp-kernel
build bt-kernel $MOD/bt-kernel
build spu-kernel $MOD/spu-kernel
build touch-drivers $MOD/touch-drivers
build dataipa $MOD/dataipa/drivers/platform/msm
build datarmnet-core $MOD/datarmnet/core
for sub in aps offload shs sch wlan perf perf_tether; do
  build datarmnet-ext-$sub $MOD/datarmnet-ext/$sub RMNET_CORE_INC_DIR=$MOD/datarmnet/core RMNET_CORE_PATH=$MOD/datarmnet/core
done
build data-emac $MOD/data-kernel/drivers/emac-dwc-eqos
build data-smem-mailbox $MOD/data-kernel/drivers/smem-mailbox
build mm-sys-ubwcp $MOD/mm-sys-kernel/ubwcp
build wlan-qcacld $MOD/wlan/qcacld-3.0 MODNAME=qca6490 DEVNAME=wlan WLAN_CTRL_NAME=wlan DYNAMIC_SINGLE_CHIP=qca6490 CONFIG_QCA_CLD_WLAN_PROFILE=qca6490 WLAN_PROFILE=qca6490

TOTAL=$(find $MOD -name '*.ko' | wc -l)
echo "- TOTAL modulos externos: $TOTAL .ko - fim $(date '+%F %T')" >> $PROG
echo "=== FIM total $TOTAL ko $(date '+%F %T') ==="
find $MOD -name '*.ko' | sort
