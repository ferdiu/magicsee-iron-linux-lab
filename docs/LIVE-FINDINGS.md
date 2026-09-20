# Live findings from physical Magicsee IRON+

Date: 2026-09-20

## Software baseline

```text
LibreELEC 12.2.1 official AMLGX
Linux 6.16.0-rc3 aarch64
DTB: /amlogic/meson-gxm-q201.dtb
```

Live DT model:

```text
Amlogic Meson GXM (S912) Q201 Development Board
```

Compatible:

```text
amlogic,q201
amlogic,s912
amlogic,meson-gxm
```

## Storage

The running system exposed:

```text
SD:   mmcblk0, SR64G, ~59.5 GiB
EMMC: mmcblk1, BWBD3R, ~29.1 GiB, HS200
```

The eMMC was detected but **never modified**.

## Wi-Fi

Confirmed:

```text
SDIO ID: sdio:c00v0271d0701
Driver:  ath10k_sdio
Radio:   qca9377 hw1.1
Firmware: WLAN.TF.1.1.1-00061-QCATFSWPZ-1
```

The driver reported:

```text
failed to fetch board data for bus=sdio,vendor=0271,device=0701,
subsystem-vendor=0000,subsystem-device=0000
from ath10k/QCA9377/hw1.0/board-2.bin
```

Nevertheless `wlan0` initialized, associated and provided SSH/network access. This means Wi-Fi is functional but its exact board calibration path remains an open question.

Firmware symlinks available on the box:

```text
/lib/firmware/ath10k/QCA9377/hw1.0/board-2.bin
/lib/firmware/ath10k/QCA9377/hw1.0/board.bin
/lib/firmware/ath10k/QCA9377/hw1.0/firmware-5.bin
/lib/firmware/ath10k/QCA9377/hw1.0/firmware-6.bin
/lib/firmware/ath10k/QCA9377/hw1.0/firmware-sdio-5.bin
/lib/firmware/qca/nvm_00230302.bin
/lib/firmware/qca/rampatch_00230302.bin
```

## Ethernet

The MAC driver works:

```text
meson8b-dwmac c9410000.ethernet
```

but the generic Q201 DT selects:

```text
Meson GXL Internal PHY
phy-mode: rmii
PHY address: 8
transceiver: internal
```

`ethtool` reported only 10/100 modes and `Link detected: no`.

The live DT contains:

```dts
ethernet@c9410000 {
    phy-mode = "rmii";
    phy-handle = <internal_phy>;
    ...
};
```

The same live DT includes an MDIO mux with:

```dts
ethernet-phy@8 {
    compatible = "ethernet-phy-id0181.4400";
    reg = <8>;
    max-speed = <100>;
};
```

The exact historical IRON+ tree instead specifies an external RGMII PHY and `GPIOZ_14` reset. Therefore Ethernet is a concrete DT-topology mismatch, not simply a missing Linux driver.

## Bluetooth

The current generic Q201 DT has:

```dts
serial@84c0 {
    compatible = "amlogic,meson-gx-uart";
    status = "disabled";
};
```

This is the `uart_A` path referenced by the DT aliases.

Only `/dev/ttyAML0` exists on the baseline, and it is the debug console (`uart_AO`, serial@4c0). No Bluetooth HCI controller exists.

The loaded `hci_uart` module includes aliases for:

```text
qcom,qca9377-bt
```

and therefore the protocol driver exists in the kernel. The problem is device-tree enumeration/configuration, not an absent Bluetooth core.

The historical Q201 family uses `GPIOX_17` for the BT reset/enable function. An upstream Amlogic QCA9377 DT example uses `uart_A` + `qcom,qca9377-bt` + `GPIOX_17` + RTS/CTS + 2 Mbps + the `wifi32k` LPO clock. This is the basis for the first BT-only candidate.

## GPU

Panfrost detects the Mali-T820 but reports:

```text
error -ENODEV: _opp_set_regulators: no regulator (mali) found
GPU Fault ... JOB_BUS_FAULT
shader power transition timeout
tiler power transition timeout
l2 power transition timeout
```

**Update 2026-09-20 (experiment 007):** confirmed working. The 950 mV fixed
`mali-supply` regulator (v0.2.2 overlay) removed the `-ENODEV` regulator
message. `/sys/kernel/debug/dri/1/name` reports `panfrost dev=d00c0000.gpu`,
Kodi's log shows `GL_RENDERER = Mali-T820 (Panfrost)` via Mesa (not a
software fallback), and no scheduler timeouts, page faults, or fatal
init errors appear under sustained real playback. The `shader/tiler/l2
power transition timeout` lines persist but are a known-cosmetic Amlogic
issue (upstream kernel patch already merged in 6.16 to reduce, not
eliminate, their frequency) and do not indicate a functional problem. A
single `GPU_SHAREABILITY_FAULT`/`DATA_INVALID_FAULT` pair was observed once
during initial warm-up and did not recur; there is no DT-level mitigation
for it on GXM/T820 (unlike G12A/G52, which get an IOMMU shareability quirk
in the Panfrost driver — GXM does not). See `experiments/007-gpu-confirmed.md`
for the full verification and research trail.

**Separate, non-GPU issue confirmed:** seeking in a video produces green
block corruption or a black frame (audio unaffected). Root cause is a known
upstream `meson-vdec` STREAMON/STREAMOFF session-lifecycle race (see
`docs/ROADMAP.md` "Known issues" and `experiments/007-gpu-confirmed.md`).
An in-flight upstream fix series exists but was reported to regress seeking
into a full hang on similar hardware, so it is intentionally not adopted
here. Not a DT/board issue.

## Other confirmed working functions

- S912/GXM CPU detection
- approximately 3 GiB memory
- HDMI TX controller
- Meson DRM framebuffer
- USB / USB HID
- Amlogic IR receiver
- microSD
- eMMC detection
