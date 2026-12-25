#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="${ROOT_DIR:-$HOME/hiphi-5.10}"
TOOLCHAIN="${TOOLCHAIN:-$HOME/toolchains/clang-r416183b}"
KERNEL_SRC="$ROOT_DIR/msm-kernel"
OUT="$KERNEL_SRC/out"
STAGE="$ROOT_DIR/staging"
DLKM_STAGE="$ROOT_DIR/vendor_dlkm_staging"
OUT_DIR="$ROOT_DIR/packed_images"
JOBS="$(nproc)"
FORCE_KERNEL="${FORCE_KERNEL:-0}"

export PATH="$TOOLCHAIN/bin:$PATH"
export PKG_CONFIG_PATH="/usr/lib/openssl-3/pkgconfig"

MAKE_FLAGS=(
  O="$OUT"
  ARCH=arm64
  LLVM=1
  LLVM_IAS=1
  CROSS_COMPILE=aarch64-linux-gnu-
  CROSS_COMPILE_COMPAT=arm-linux-gnueabi-
  HOSTLDFLAGS="-Wl,-rpath,/usr/lib/openssl-3"
)

echo "1/7 setting up symlinks"
mkdir -p "$KERNEL_SRC/arch/arm64/boot/dts/vendor"
ln -sfn "$ROOT_DIR/devicetree/kernel-devicetree/qcom" "$KERNEL_SRC/arch/arm64/boot/dts/vendor/qcom"
ln -sfn "$ROOT_DIR/devicetree/kernel-audio-devicetree" "$KERNEL_SRC/arch/arm64/boot/dts/vendor/qcom/audio"
ln -sfn "$ROOT_DIR/devicetree/kernel-camera-devicetree" "$KERNEL_SRC/arch/arm64/boot/dts/vendor/qcom/camera"
ln -sfn "$ROOT_DIR/devicetree/kernel-display-devicetree" "$KERNEL_SRC/arch/arm64/boot/dts/vendor/qcom/display"
ln -sfn "$ROOT_DIR/devicetree/kernel-mmrm-devicetree" "$KERNEL_SRC/arch/arm64/boot/dts/vendor/qcom/mmrm"
ln -sfn "$ROOT_DIR/devicetree/kernel-video-devicetree" "$KERNEL_SRC/arch/arm64/boot/dts/vendor/qcom/video"
ln -sfn "$ROOT_DIR/vendor/qcom/opensource" "$ROOT_DIR/opensource"

echo "2/7 configuring kernel core and dtbs"
cd "$KERNEL_SRC"
mkdir -p "$OUT"
if [[ "$FORCE_KERNEL" == "1" || ! -f "$OUT/.config" ]]; then
  ./scripts/kconfig/merge_config.sh -m -O "$OUT" \
    arch/arm64/configs/gki_defconfig \
    arch/arm64/configs/vendor/waipio_GKI.config \
    arch/arm64/configs/vendor/ext_config/moto-waipio.config \
    arch/arm64/configs/vendor/ext_config/moto-waipio-hiphi.config \
    arch/arm64/configs/vendor/ext_config/moto-waipio-gki.config

  ./scripts/config --file "$OUT/.config" \
    -d TRIM_UNUSED_KSYMS \
    -d LTO_CLANG_FULL \
    -e LTO_CLANG_THIN \
    -d WERROR \
    -e BUILD_ARM64_DT_OVERLAY

  make "${MAKE_FLAGS[@]}" olddefconfig
fi

make -j"$JOBS" "${MAKE_FLAGS[@]}" Image modules dtbs

echo "3/7 building techpack dtbos"
for dt in kernel-mmrm-devicetree kernel-video-devicetree kernel-audio-devicetree kernel-camera-devicetree kernel-display-devicetree; do
  make -C "$ROOT_DIR/devicetree/$dt" -j"$JOBS" \
    KERNEL_SRC="$KERNEL_SRC" M="../devicetree/$dt" MSM_ARCH=waipio "${MAKE_FLAGS[@]}"
done

echo "4/7 building qcom techpacks"
make -C "$ROOT_DIR/vendor/qcom/opensource/mmrm-driver" -j"$JOBS" \
  KERNEL_SRC="$KERNEL_SRC" M="../vendor/qcom/opensource/mmrm-driver" "${MAKE_FLAGS[@]}"
MMRM_SYMS="$KERNEL_SRC/vendor/qcom/opensource/mmrm-driver/Module.symvers"

for mod in video-driver camera-kernel cvp-kernel eva-kernel; do
  make -C "$ROOT_DIR/vendor/qcom/opensource/$mod" -j"$JOBS" \
    KERNEL_SRC="$KERNEL_SRC" M="../vendor/qcom/opensource/$mod" \
    ROOT_DIR="$ROOT_DIR" KERNEL_DIR=msm-kernel MSM_ARCH=waipio \
    KBUILD_EXTRA_SYMBOLS="$MMRM_SYMS" "${MAKE_FLAGS[@]}"
done

make -C "$KERNEL_SRC" -j"$JOBS" \
  M="../vendor/qcom/opensource/display-drivers/msm" \
  DISPLAY_ROOT="$ROOT_DIR/vendor/qcom/opensource/display-drivers" \
  KBUILD_EXTRA_SYMBOLS="$MMRM_SYMS" \
  KCFLAGS="-I$KERNEL_SRC/drivers/clk/qcom" \
  "${MAKE_FLAGS[@]}" modules
DRM_SYMS="$KERNEL_SRC/vendor/qcom/opensource/display-drivers/msm/Module.symvers"

make -C "$KERNEL_SRC" -j"$JOBS" \
  M="../vendor/qcom/opensource/audio-kernel" \
  AUDIO_ROOT="$ROOT_DIR/vendor/qcom/opensource/audio-kernel" \
  MODNAME=audio "${MAKE_FLAGS[@]}" modules

make -C "$ROOT_DIR/vendor/qcom/opensource/dataipa/drivers/platform/msm" -j"$JOBS" \
  KERNEL_SRC="$KERNEL_SRC" M="../vendor/qcom/opensource/dataipa/drivers/platform/msm" "${MAKE_FLAGS[@]}"

make -C "$KERNEL_SRC" -j"$JOBS" \
  M="../vendor/qcom/opensource/datarmnet/core" "${MAKE_FLAGS[@]}" modules

RMNET_CORE_SRC="$ROOT_DIR/vendor/qcom/opensource/datarmnet/core"
for sub in aps offload shs sch wlan perf perf_tether; do
  EXTRA_SYMS="$(find "$KERNEL_SRC/vendor/qcom/opensource/datarmnet" "$KERNEL_SRC/vendor/qcom/opensource/datarmnet-ext" -name "Module.symvers" 2>/dev/null | tr '\n' ' ')"
  make -C "$KERNEL_SRC" -j"$JOBS" \
    M="../vendor/qcom/opensource/datarmnet-ext/$sub" \
    RMNET_CORE_INC_DIR="$RMNET_CORE_SRC" RMNET_CORE_PATH="$RMNET_CORE_SRC" \
    KBUILD_EXTRA_SYMBOLS="$EXTRA_SYMS" "${MAKE_FLAGS[@]}" modules
done

find "$KERNEL_SRC/vendor/qcom/opensource/wlan" -name "qca_cld3_qca6490.ko" -delete 2>/dev/null || true

WLAN_DIR="$ROOT_DIR/vendor/qcom/opensource/wlan/qcacld-3.0"

make -C "$WLAN_DIR" -j"$JOBS" \
  KERNEL_SRC="$KERNEL_SRC" \
  M="$WLAN_DIR" \
  MODNAME=qca6490 DEVNAME=wlan WLAN_CTRL_NAME=wlan DYNAMIC_SINGLE_CHIP=qca6490 \
  CONFIG_QCA_CLD_WLAN_PROFILE=qca6490 \
  WLAN_PROFILE=qca6490 \
  "${MAKE_FLAGS[@]}"

echo "5/7 building motorola modules"
get_moto_syms() {
  find "$KERNEL_SRC/motorola/kernel/modules" -name "Module.symvers" 2>/dev/null | tr '\n' ' '
}

MOTO_BASE=(
  drivers/mmi_info drivers/mmi_annotate drivers/mmi_relay
  drivers/misc/mmi_sys_temp drivers/misc/utag drivers/sensors
  drivers/power/mmi_charger drivers/moto_mm drivers/moto_mmap_fault
  drivers/moto_f_mass_storage drivers/moto_f_usbnet
  drivers/regulator/slg5bm43670 drivers/nfc/st21nfc drivers/watchdogtest
)
for mod in "${MOTO_BASE[@]}"; do
  make -C "$KERNEL_SRC" -j"$JOBS" \
    M="../motorola/kernel/modules/$mod" TOP="$ROOT_DIR" ANDROID_BUILD_TOP="$ROOT_DIR" \
    KBUILD_EXTRA_SYMBOLS="$DRM_SYMS $(get_moto_syms)" \
    KCFLAGS="-I$ROOT_DIR/motorola/kernel/modules/include" "${MAKE_FLAGS[@]}" modules
done

make -C "$KERNEL_SRC" -j"$JOBS" \
  M="../motorola/kernel/modules/drivers/input/touchscreen/touchscreen_mmi" \
  TOP="$ROOT_DIR" ANDROID_BUILD_TOP="$ROOT_DIR" TARGET_PRODUCT=hiphi \
  CONFIG_DRM_PANEL_EVENT_NOTIFICATIONS=y CONFIG_TS_KERNEL_USE_GKI=y \
  CONFIG_DRM_DYNAMIC_REFRESH_RATE=y CONFIG_BOARD_USES_DOUBLE_TAP_CTRL=y \
  KBUILD_EXTRA_SYMBOLS="$DRM_SYMS $(get_moto_syms)" \
  KCFLAGS="-I$ROOT_DIR/motorola/kernel/modules/include" "${MAKE_FLAGS[@]}" modules

make -C "$KERNEL_SRC" -j"$JOBS" \
  M="../motorola/kernel/modules/drivers/moto_swap" \
  TOP="$ROOT_DIR" ANDROID_BUILD_TOP="$ROOT_DIR" \
  CONFIG_HYBRIDSWAP=y CONFIG_HYBRIDSWAP_CORE=y CONFIG_HYBRIDSWAP_SWAPD=y CONFIG_HYBRIDSWAP_ZRAM=y \
  KBUILD_EXTRA_SYMBOLS="$(get_moto_syms)" \
  KCFLAGS="-I$ROOT_DIR/motorola/kernel/modules/include" "${MAKE_FLAGS[@]}" modules

MOTO_DEPS=(
  drivers/power/bm_adsp_ulog drivers/power/qti_glink_charger
  drivers/power/smart_pen_charger drivers/input/touchscreen/goodix_berlin_mmi
  drivers/input/touchscreen/stmicro_mmi drivers/input/misc/goodix_fod_mmi
  drivers/input/misc/fpc_fps_mmi drivers/misc/hall drivers/misc/pen
)
for mod in "${MOTO_DEPS[@]}"; do
  make -C "$KERNEL_SRC" -j"$JOBS" \
    M="../motorola/kernel/modules/$mod" TOP="$ROOT_DIR" ANDROID_BUILD_TOP="$ROOT_DIR" \
    TARGET_PRODUCT=hiphi CONFIG_DRM_PANEL_EVENT_NOTIFICATIONS=y \
    CONFIG_INPUT_TOUCHSCREEN_MMI=y CONFIG_TS_KERNEL_USE_GKI=y \
    CONFIG_BOARD_USES_DOUBLE_TAP_CTRL=y CONFIG_GOODIX_ESD_ENABLE=y \
    CONFIG_GTP_FOD=y CONFIG_GTP_DDA_STYLUS=y \
    KBUILD_EXTRA_SYMBOLS="$DRM_SYMS $(get_moto_syms)" \
    KCFLAGS="-I$ROOT_DIR/motorola/kernel/modules/include" "${MAKE_FLAGS[@]}" modules
done

make -C "$KERNEL_SRC" -j"$JOBS" \
  M="../motorola/kernel/modules/drivers/misc/sx937x" \
  TOP="$ROOT_DIR" ANDROID_BUILD_TOP="$ROOT_DIR" TARGET_PRODUCT=hiphi \
  KBUILD_EXTRA_SYMBOLS="$(get_moto_syms)" \
  KCFLAGS="-I$ROOT_DIR/motorola/kernel/modules/include -I$KERNEL_SRC/drivers/base" \
  "${MAKE_FLAGS[@]}" modules

make -C "$KERNEL_SRC" -j"$JOBS" \
  M="../motorola/kernel/modules/drivers/power/qpnp_adaptive_charge" \
  TOP="$ROOT_DIR" ANDROID_BUILD_TOP="$ROOT_DIR" CONFIG_USE_MMI_CHARGER=y \
  KBUILD_EXTRA_SYMBOLS="$(get_moto_syms)" \
  KCFLAGS="-I$ROOT_DIR/motorola/kernel/modules/include" "${MAKE_FLAGS[@]}" modules

echo "6/7 staging and stripping modules"
rm -rf "$STAGE"
mkdir -p "$STAGE/modules" "$STAGE/dtb" "$STAGE/dtbo/base" "$STAGE/dtbo/techpack" "$OUT_DIR"

cp "$OUT/arch/arm64/boot/Image" "$STAGE/"
cp "$OUT/System.map" "$STAGE/"
find "$OUT/arch/arm64/boot/dts" -name "*.dtb" -exec cp -f {} "$STAGE/dtb/" \;
find "$OUT/arch/arm64/boot/dts" -name "*hiphi*.dtbo" -exec cp -f {} "$STAGE/dtbo/base/" \;
find "$KERNEL_SRC/devicetree" -name "*.dtbo" -exec cp -f {} "$STAGE/dtbo/techpack/" \;
find "$OUT" "$KERNEL_SRC/vendor" "$KERNEL_SRC/motorola" "$ROOT_DIR/vendor" -name "*.ko" -exec cp -f {} "$STAGE/modules/" \;
rm -f "$STAGE/modules/wlan.ko"
"$TOOLCHAIN/bin/llvm-strip" --strip-debug "$STAGE/modules/"*.ko

echo "7/7 packing boot, dtbo and vendor_dlkm"
mkbootimg \
  --header_version 4 --os_version 12.0.0 --os_patch_level 2024-11 \
  --kernel "$STAGE/Image" \
  --ramdisk "$ROOT_DIR/stock_images/boot_unpacked/ramdisk" \
  --output "$OUT_DIR/boot.img"

avbtool add_hash_footer \
  --image "$OUT_DIR/boot.img" --partition_size 100663296 --partition_name boot --algorithm NONE \
  --prop com.android.build.boot.fingerprint:motorola/hiphi/hiphi:12/U1SHS34.1-177-6-4/a6297:user/release-keys \
  --prop com.android.build.boot.os_version:12 \
  --prop com.android.build.boot.security_patch:2025-02-01

cp -f "$ROOT_DIR/stock_images/stock_dtbo.img" "$OUT_DIR/dtbo.img"

KVER="$(cat "$OUT/include/config/kernel.release")"
rm -rf "$DLKM_STAGE"
mkdir -p "$DLKM_STAGE/lib/modules/$KVER"
cp -a "$ROOT_DIR/stock_images/mnt_vendor_dlkm/etc" "$DLKM_STAGE/"
cp -f "$STAGE/modules/"*.ko "$DLKM_STAGE/lib/modules/$KVER/"
depmod -a -e -F "$STAGE/System.map" -b "$DLKM_STAGE" "$KVER"
mv -f "$DLKM_STAGE/lib/modules/$KVER/"* "$DLKM_STAGE/lib/modules/"
rmdir "$DLKM_STAGE/lib/modules/$KVER"
sed -i "s|$KVER/||g; s|extra/||g" "$DLKM_STAGE/lib/modules/modules.dep"

if [[ -f "$ROOT_DIR/stock_meta/vendor_dlkm.modules.load" ]]; then
  : > "$DLKM_STAGE/lib/modules/modules.load"
  while IFS= read -r m; do
    [[ -z "$m" || "$m" == \#* ]] && continue
    if [[ -f "$DLKM_STAGE/lib/modules/$m" || -f "$DLKM_STAGE/lib/modules/${m}.ko" ]]; then
      echo "$m" >> "$DLKM_STAGE/lib/modules/modules.load"
    fi
  done < "$ROOT_DIR/stock_meta/vendor_dlkm.modules.load"
fi

cp -f "$ROOT_DIR/stock_meta/modules.blocklist" "$DLKM_STAGE/lib/modules/" 2>/dev/null || true
cp -f "$ROOT_DIR/stock_meta/modules.softdep" "$DLKM_STAGE/lib/modules/" 2>/dev/null || true

USED_KB="$(du -sk "$DLKM_STAGE" | awk '{print $1}')"
BLOCKS=$(( (USED_KB * 1024 * 120 / 100 + 4095) / 4096 ))
(( BLOCKS < 30142 )) && BLOCKS=30142

IMG_RAW="$OUT_DIR/vendor_dlkm_raw.img"
rm -f "$IMG_RAW"
dd if=/dev/zero of="$IMG_RAW" bs=4096 count="$BLOCKS" status=none
mke2fs -O ^has_journal -b 4096 -L vendor_dlkm -M /vendor_dlkm -m 0 -t ext4 "$IMG_RAW"
e2fsdroid -e -S "$ROOT_DIR/stock_meta/file_contexts" -f "$DLKM_STAGE" -a /vendor_dlkm "$IMG_RAW"
cp -f "$IMG_RAW" "$OUT_DIR/vendor_dlkm.img"

echo "done: $OUT_DIR"
ls -lh "$OUT_DIR/boot.img" "$OUT_DIR/dtbo.img" "$OUT_DIR/vendor_dlkm_raw.img" "$OUT_DIR/vendor_dlkm.img"
