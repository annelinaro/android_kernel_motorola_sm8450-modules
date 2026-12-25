#!/bin/bash
ROOT=$HOME/hiphi-6.6-los; KSRC=$ROOT/kernel; OUT=$KSRC/out
PROG=$ROOT/PROGRESSO-6.6.md; LOG=$ROOT/build-motorola.log
export ARCH=arm64 LLVM=1 LLVM_IAS=1 CROSS_COMPILE=aarch64-linux-gnu-
export ANDROID_BUILD_TOP=$ROOT/android-top TOP=$ROOT/android-top
exec >> $LOG 2>&1
echo "## Drivers Motorola 6.6 $(date '+%F %T')" >> $PROG
build() {
  local name=$1; local dir=$2; shift 2
  echo "- [$name] iniciando $(date '+%T')" >> $PROG; echo "===== $name $(date '+%T') ====="
  make -C $KSRC O=$OUT M=../$dir -j4 modules "$@"
  local rc=$?; local ko=$(find $KSRC/$dir $ROOT/$dir -maxdepth 2 -name '*.ko' 2>/dev/null | xargs -r -n1 basename | sort -u | wc -l)
  if [ $rc -eq 0 ]; then echo "- [$name] OK $(date '+%T') - $ko .ko" >> $PROG; else echo "- [$name] FALHOU rc=$rc $(date '+%T') - $ko .ko" >> $PROG; fi
  echo "===== $name rc=$rc $ko ko ====="
}
build st21nfc modules/st/opensource/driver CONFIG_NFC_ST21NFC=m NFC_ROOT=$ROOT/modules/st/opensource/driver
build sensors_class motorola/drivers/sensors
build utags motorola/drivers/misc/utag
build mmi_annotate motorola/drivers/mmi_annotate
build mmi_relay motorola/drivers/mmi_relay CONFIG_MMI_RELAY=m
build mmi_sys_temp motorola/drivers/misc/mmi_sys_temp
build mmi_info motorola/drivers/mmi_info
build hall motorola/drivers/misc/hall
build sx937x motorola/drivers/misc/sx937x KCFLAGS="-I$KSRC/drivers/base"
build mmi_charger motorola/drivers/power/mmi_charger CONFIG_USE_MMI_CHARGER=m
build qpnp_adaptive motorola/drivers/power/qpnp_adaptive_charge CONFIG_USE_MMI_CHARGER=m
build bm_adsp_ulog motorola/drivers/power/bm_adsp_ulog
build qti_glink motorola/drivers/power/qti_glink_charger
build smart_pen motorola/drivers/power/smart_pen_charger
build fpc_fps motorola/drivers/input/misc/fpc_fps_mmi
build goodix_fod motorola/drivers/input/misc/goodix_fod_mmi CONFIG_MMI_RELAY=m
build touchscreen_mmi motorola/drivers/input/touchscreen/touchscreen_mmi KCFLAGS="-DCONFIG_DRM_PANEL_EVENT_NOTIFICATIONS"
build goodix_berlin motorola/drivers/input/touchscreen/goodix_berlin_mmi KCFLAGS="-DCONFIG_DRM_PANEL_EVENT_NOTIFICATIONS -Wno-error=unused-but-set-variable"
echo "- TOTAL motorola .ko: $(find $KSRC/motorola $KSRC/modules/st -name '*.ko' 2>/dev/null | xargs -r -n1 basename | sort -u | wc -l) - fim $(date '+%F %T')" >> $PROG
