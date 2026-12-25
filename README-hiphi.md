# hiphi kernel modules 6.6

Motorola Edge 30 Pro (hiphi, SM8450) external modules, branch
`hiphi-6.6`.

Base: LineageOS `android_kernel_qcom_sm8450-modules`, branch
`lineage-23.2-6.6` (HEAD c30ff20), plus `motorola/` drivers ported
from the 5.10 stock source (charger, fingerprint, NFC, sensors,
touchscreen_mmi, hall, sx937x, qti_glink/smart_pen and friends) and
the build/pack scripts used locally. Snapshot branch: single orphan
commit, no imported history. No KernelSU, no preroot.

Kernel: `android_kernel_motorola_sm8450`, branch `hiphi-6.6`
(LineageOS sm8750 6.6.164 core).
