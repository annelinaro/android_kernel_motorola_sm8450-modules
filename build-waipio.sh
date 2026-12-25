#!/bin/bash
set -x
cd ~/hiphi-6.6-los/kernel
export ARCH=arm64 LLVM=1 LLVM_IAS=1
make O=out gki_defconfig
scripts/kconfig/merge_config.sh -O out out/.config arch/arm64/configs/vendor/waipio_perf.config arch/arm64/configs/vendor/hiphi-hostfix.config
make O=out olddefconfig
make O=out -j6 Image modules
echo BUILD_EXIT:$?
ls -lh out/arch/arm64/boot/Image
find out -name "*.ko" | wc -l
