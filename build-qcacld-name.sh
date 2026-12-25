#!/bin/bash
ROOT=$HOME/hiphi-6.6-los; KSRC=$ROOT/kernel; OUT=$KSRC/out; MOD=$ROOT/modules/qcom/opensource
PROG=$ROOT/PROGRESSO-6.6.md; LOG=$ROOT/build-modules.log
exec >> $LOG 2>&1
echo "- [wlan-qcacld-nome] iniciando $(date '+%T')" >> $PROG
echo "===== wlan-qcacld-nome $(date '+%T') ====="
make -C $KSRC -j4 M=../modules/qcom/opensource/wlan/qcacld-3.0 O=$OUT ARCH=arm64 LLVM=1 LLVM_IAS=1 CROSS_COMPILE=aarch64-linux-gnu- WLAN_ROOT=$MOD/wlan/qcacld-3.0 CONFIG_QCA_CLD_WLAN=m CONFIG_QCA_WIFI_ISOC=0 CONFIG_QCA_WIFI_2_0=1 MODNAME=qca6490 DEVNAME=wlan WLAN_CTRL_NAME=wlan DYNAMIC_SINGLE_CHIP=qca6490 WLAN_PROFILE=qca6490 CONFIG_QCA_CLD_WLAN_PROFILE=waipio_gki_qca6490 CONFIG_ATH_PROCFS_DIAG_SUPPORT=y KBUILD_EXTRA_SYMBOLS=$ROOT/kernel/modules/qcom/opensource/dataipa/drivers/platform/msm/Module.symvers KBUILD_EXTRA_SYMBOLS+=$ROOT/kernel/modules/qcom/opensource/wlan/platform/Module.symvers KCFLAGS="-I$ROOT/extra-include -I$MOD/wlan/platform/inc" modules
rc=$?
ko=$(find $KSRC/modules/qcom/opensource/wlan/qcacld-3.0 -maxdepth 1 -name '*.ko' | wc -l)
if [ $rc -eq 0 ]; then echo "- [wlan-qcacld-nome] OK $(date '+%T') - $ko .ko" >> $PROG; else echo "- [wlan-qcacld-nome] FALHOU rc=$rc $(date '+%T')" >> $PROG; fi
ls -lh $KSRC/modules/qcom/opensource/wlan/qcacld-3.0/*.ko
TOTAL=$(find $KSRC/modules/qcom/opensource -name '*.ko' | wc -l)
echo "- TOTAL modulos externos: $TOTAL .ko - fim $(date '+%F %T')" >> $PROG
echo "=== FIM nome rc=$rc total $TOTAL ==="
