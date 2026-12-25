# hiphi kernel modules 5.10

Motorola Edge 30 Pro (hiphi, SM8450) external modules, branch
`hiphi-5.10`, in the build layout used by `build.sh`.

Base: stock Motorola source for hiphi — `motorola/kernel/modules` plus
QCOM techpacks under `vendor/qcom/opensource/` (audio, camera, cvp,
eva, dataipa, datarmnet, mmrm, video, wlan/qcacld-3.0 and friends;
display-drivers from LineageOS, placed at
`vendor/qcom/opensource/display-drivers`, `build.sh` paths adjusted). Snapshot
branch: single orphan commit, no imported history.

Local fixes include: qcacld CFI `update_status` signature (996695f,
fixes shutdown/reboot hang), camera flash state and ISP rt-wrapper
fallback (bb96ef7, 26a95a3), qca6490 WiFi naming/ini/control node.
No KernelSU, no preroot.

Kernel: `android_kernel_motorola_sm8450`, branch `hiphi-5.10`.
