#!/bin/bash
set -e
ROOT=$HOME/hiphi-6.6-los
K=$ROOT/kernel
OUT=$ROOT/packed_images
STAGE=$ROOT/stage66
KVER=6.6.164-4k-g624b2e8d007c
mkdir -p $OUT
rm -rf $STAGE
mkdir -p $STAGE/modules
find $K/out $K/modules/qcom/opensource $K/motorola $K/modules/st -name "*.ko" -exec cp -f {} $STAGE/modules/ \;
echo "ko staged: $(ls $STAGE/modules/*.ko | wc -l)"
llvm-strip --strip-debug $STAGE/modules/*.ko
cp $K/out/arch/arm64/boot/Image $STAGE/
cp $K/out/System.map $STAGE/

python3 - <<'PY'
import pathlib
stage = pathlib.Path.home() / "hiphi-6.6-los/stage66/modules"
have = {p.name for p in stage.glob("*.ko")}
rename = {
 "qca_cld3_qca6490.ko": "qca6490.ko",
 "st21nfc.ko": "stm_nfc_i2c.ko",
 "pmic_glink.ko": "qti_pmic_glink.ko",
 "ufs_qcom.ko": "ufs-qcom.ko",
 "phy-qcom-ufs-qmp-v4-waipio.ko": "phy-qcom-ufs.ko",
 "qcom_ipcc.ko": "qcom-ipcc.ko",
 "qpnp-amoled-regulator.ko": "qcom-amoled-regulator.ko",
 "qti-adc-tm.ko": "qcom-spmi-adc-tm5.ko",
 "qti_battery_charger_main.ko": "qti_battery_charger.ko",
 "qseecom-mod.ko": "qseecom_dlkm.ko",
 "smcinvoke_mod.ko": "smcinvoke_dlkm.ko",
 "ucsi_glink.ko": "ucsi_qti_glink.ko",
 "ssusb-redriver-ps5169.ko": "redriver.ko",
 "gpi.ko": "msm_gpi.ko",
}
def filt(src, dst, extra=False):
    out = []
    for line in pathlib.Path(src).read_text().splitlines():
        m = line.strip()
        if not m or m.startswith("#"):
            continue
        m = rename.get(m, m)
        if m in have and m not in out:
            out.append(m)
    if extra:
        for m in sorted(have):
            if m not in out:
                out.append(m)
    pathlib.Path(dst).write_text("\n".join(out) + "\n")
    print(dst, len(out))
home = pathlib.Path.home()
filt(home/"hiphi-5.10/stock_meta/vendor_dlkm.modules.load", stage/"modules.load.dlkm", extra=True)
filt(home/"hiphi-5.10/vendor_boot_fix/ramdisk/lib/modules/modules.load", stage/"modules.load.vb")
filt(home/"hiphi-5.10/vendor_boot_fix/ramdisk/lib/modules/modules.load.recovery", stage/"modules.load.vb.recovery")
PY

echo "== boot.img"
mkbootimg --header_version 4 --os_version 12.0.0 --os_patch_level 2024-11 \
  --kernel $STAGE/Image \
  --ramdisk $HOME/hiphi-5.10/stock_images/boot_unpacked/ramdisk \
  --output $OUT/boot.img
avbtool add_hash_footer --image $OUT/boot.img --partition_size 100663296 --partition_name boot --algorithm NONE \
  --prop com.android.build.boot.fingerprint:motorola/hiphi/hiphi:12/U1SHS34.1-177-6-4/a6297:user/release-keys \
  --prop com.android.build.boot.os_version:12 \
  --prop com.android.build.boot.security_patch:2025-02-01

echo "== dtbo.img"
D=$K/out/arch/arm64/boot/dts/vendor/qcom
python3 $HOME/hiphi-5.10/mkdtboimg.py create $OUT/dtbo.img --page_size=4096 \
  $D/waipio-hiphi-pvt2-full-overlay.dtbo $D/waipio-hiphi-pvt2-row-full-overlay.dtbo
truncate -s 25165824 $OUT/dtbo.img

echo "== vendor_boot.img"
rm -rf $STAGE/ramdisk $STAGE/depmod_root
cp -a $HOME/hiphi-5.10/vendor_boot_fix/ramdisk $STAGE/ramdisk
mkdir -p $STAGE/depmod_root/lib/modules/$KVER
cp $STAGE/modules/modules.load.vb $STAGE/ramdisk/lib/modules/modules.load
cp $STAGE/modules/modules.load.vb.recovery $STAGE/ramdisk/lib/modules/modules.load.recovery
for m in $(cat $STAGE/modules/modules.load.vb.recovery); do cp -f $STAGE/modules/$m $STAGE/depmod_root/lib/modules/$KVER/; done
depmod -a -e -F $STAGE/System.map -b $STAGE/depmod_root $KVER 2>$STAGE/depmod-vb.err || true
tail -5 $STAGE/depmod-vb.err
rm -f $STAGE/ramdisk/lib/modules/*.ko
cp $STAGE/depmod_root/lib/modules/$KVER/*.ko $STAGE/ramdisk/lib/modules/
sed -E 's#(^| )([A-Za-z0-9_.-]+\.ko)#\1/lib/modules/\2#g' $STAGE/depmod_root/lib/modules/$KVER/modules.dep > $STAGE/ramdisk/lib/modules/modules.dep
cp $STAGE/depmod_root/lib/modules/$KVER/modules.alias $STAGE/ramdisk/lib/modules/modules.alias
cp $HOME/hiphi-5.10/stock_meta/modules.blocklist $STAGE/ramdisk/lib/modules/ 2>/dev/null || true
cp $HOME/hiphi-5.10/stock_meta/modules.softdep $STAGE/ramdisk/lib/modules/ 2>/dev/null || true
echo "vendor_boot ko: $(ls $STAGE/ramdisk/lib/modules/*.ko | wc -l)"
cd $STAGE/ramdisk && find . | cpio -o -H newc --quiet > $STAGE/ramdisk.cpio && cd $ROOT
lz4 -l -9 -f $STAGE/ramdisk.cpio $STAGE/ramdisk.lz4
mkbootimg --header_version 4 --base 0 --vendor_boot $OUT/vendor_boot.img \
  --vendor_cmdline "video=vfb:640x400,bpp=32,memsize=3072000 printk.devkmsg=on firmware_class.path=/data/vendor/param/firmware bootconfig" \
  --dtb $D/waipio-moto-hiphi-base.dtb \
  --vendor_ramdisk $STAGE/ramdisk.lz4 \
  --vendor_bootconfig $HOME/hiphi-5.10/vendor_boot_fix/unpacked/bootconfig \
  --pagesize 4096 --kernel_offset 0x00008000 --ramdisk_offset 0x01000000 --tags_offset 0x00000100 --dtb_offset 0x01f00000

echo "== vendor_dlkm.img"
rm -rf $STAGE/dlkm $STAGE/dlkm_root
mkdir -p $STAGE/dlkm/lib/modules $STAGE/dlkm_root/lib/modules/$KVER
cp -a $HOME/hiphi-5.10/stock_images/mnt_vendor_dlkm/etc $STAGE/dlkm/
cp $STAGE/modules/*.ko $STAGE/dlkm_root/lib/modules/$KVER/
depmod -a -e -F $STAGE/System.map -b $STAGE/dlkm_root $KVER 2>$STAGE/depmod-dlkm.err || true
tail -5 $STAGE/depmod-dlkm.err
cp $STAGE/dlkm_root/lib/modules/$KVER/*.ko $STAGE/dlkm/lib/modules/
for f in modules.dep modules.alias modules.symbols; do
  sed "s|$KVER/||g; s|extra/||g" $STAGE/dlkm_root/lib/modules/$KVER/$f > $STAGE/dlkm/lib/modules/$f 2>/dev/null || true
done
cp $STAGE/modules/modules.load.dlkm $STAGE/dlkm/lib/modules/modules.load
cp $HOME/hiphi-5.10/stock_meta/modules.blocklist $STAGE/dlkm/lib/modules/ 2>/dev/null || true
cp $HOME/hiphi-5.10/stock_meta/modules.softdep $STAGE/dlkm/lib/modules/ 2>/dev/null || true
USED_KB=$(du -sk $STAGE/dlkm | awk '{print $1}')
BLOCKS=$(( (USED_KB * 1024 * 120 / 100 + 4095) / 4096 ))
echo "dlkm used_kb=$USED_KB blocks=$BLOCKS"
rm -f $OUT/vendor_dlkm_raw.img
dd if=/dev/zero of=$OUT/vendor_dlkm_raw.img bs=4096 count=$BLOCKS status=none
mke2fs -O ^has_journal -b 4096 -L vendor_dlkm -M /vendor_dlkm -m 0 -t ext4 $OUT/vendor_dlkm_raw.img >/dev/null 2>&1
e2fsdroid -e -S $HOME/hiphi-5.10/stock_meta/file_contexts -f $STAGE/dlkm -a /vendor_dlkm $OUT/vendor_dlkm_raw.img
cp -f $OUT/vendor_dlkm_raw.img $OUT/vendor_dlkm.img

ls -la $OUT/
sha256sum $OUT/boot.img $OUT/vendor_boot.img $OUT/dtbo.img $OUT/vendor_dlkm.img | tee $OUT/sha256sums.txt
echo PACK_DONE
