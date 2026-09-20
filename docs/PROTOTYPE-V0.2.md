# Magicsee IRON+ combined single-deploy prototype v0.2

Date: 2026-09-20
Status: **READY TO BUILD AND SINGLE-DEPLOY; NOT HARDWARE-TESTED**

## Design

v0.2 is an **offline DT overlay** applied to the exact `meson-gxm-q201.dtb` that already booted the physical IRON+ under LibreELEC 12.2.1. The overlay is merged into an ordinary final DTB with `fdtoverlay` before the SD card is modified.

This avoids maintaining a second complete board DTS for the deployment path and minimizes the amount of unproven state being changed at once.

## Combined changes

### Wi-Fi / SDIO

The live generic Q201 configuration already uses GPIOX_6 for `sdio-pwrseq` reset, matching the historical IRON+ WLAN power line. The prototype therefore leaves the proven SDIO/Wi-Fi path unchanged and uses the separate historical GPIOX_17 line for Bluetooth.

The base already has the correct Wi-Fi power/reset GPIO, so it is left unchanged. Wi-Fi calibration/`board-2.bin` remains unchanged because Wi-Fi is already functional.

### Bluetooth

Enables `uart_A`, keeps the existing RTS/CTS pinmux, and creates a `qcom,qca9377-bt` child using GPIOX_17, 32.768 kHz LPO and 2 Mbps. The current QCA9377 binding requires `compatible`, `clocks`, and `enable-gpios`; the modern Amlogic example uses the same QCA9377/UART/GPIO/LPO structure.

### Ethernet

Switches the MAC from the Q201 internal RMII PHY to an external MDIO PHY in RGMII mode. Uses the mainline GXM Q200 pattern: external PHY at MDIO address 0, max speed 1000, 2 ns TX delay, GPIOZ_14 reset, 10 ms assertion and 80 ms deassertion. The PHY compatible is generic C22 because the physical IRON+ PHY part number has not been read yet.

The historical IRON+ tree additionally contains GPIOZ_4/GPIOZ_5 and vendor `mc_val`/`cali_val` properties. v0.2 intentionally does not add those yet.

### GPU

Adds a fixed 950 mV, always-on regulator to the existing GXM Mali-T820 node. This satisfies the missing `mali-supply` dependency using a software model of an already-powered rail; it has no GPIO and does not control the physical voltage.

The existing GXM OPP table is already 950 mV across its listed frequencies. The prototype therefore tests whether the missing regulator dependency contributes to the Panfrost failure. It is **not** evidence that GPU acceleration is fixed; power-transition/JOB faults must be checked after boot.

### Memory

Reasserts the observed physical IRON+ 3 GiB memory range `0xb8000000` so the overlay does not depend on any future change to the base DT's memory node.

## Correction discovered before hardware deployment

The first v0.2 overlay draft had two implementation errors discovered from the real live DT:

1. Overlay fragments must be children of the root node. The draft placed `fragment@N` at the DTS top level, which caused the `dtc` syntax error at line 28.
2. Hard-coded GPIO offsets were wrong for Meson GXL. In the live DT, GPIOX_6 is global GPIO 85 (`0x55`) and GPIOX_17 is global GPIO 96. The known-good base already uses GPIOX_6 for SDIO power/reset, so the corrected v0.2 overlay leaves SDIO unchanged and gives Bluetooth the separate GPIOX_17 line.

The corrected source uses symbolic GXL GPIO bindings instead of hard-coded offsets. The verification script therefore expects the decompiled BT GPIO value `96`, which is upstream GXL `GPIOX_17`.

## Deployment

Build the overlay:

```bash
./scripts/compile-prototype-v0.2.sh
```

Apply it to the working Q201 DTB already on the SD card:

```bash
./scripts/apply-prototype-v0.2.sh /run/media/$USER/LIBREELEC/amlogic/meson-gxm-q201.dtb
```

Stage the final DTB and change only `uEnv.ini`:

```bash
./scripts/stage-prototype-v0.2.sh /run/media/$USER/LIBREELEC
sync
```

The SD card now contains both the known-good Q201 DTB and the experimental IRON+ DTB. The eMMC is not accessed.

## First boot evidence to collect

```bash
uname -a
cat /proc/device-tree/model
ip -br link
ethtool eth0
bluetoothctl show
ls -l /sys/class/bluetooth
dmesg | grep -Ei 'dwmac|eth|phy|mdio|rgmii|rmii|qca9377|ath10k|bluetooth|hci|panfrost|mali'
```

For GPU specifically, look for both disappearance of `no regulator (mali) found` and whether the repeated shader/tiler/L2 power timeout messages continue.

## Rollback

```bash
./scripts/rollback-uenv-v0.2.sh /run/media/$USER/LIBREELEC
sync
```

This returns boot selection to the original Q201 DTB. The original DTB itself is never overwritten.

## Single-command deployment

After the official image is written to SD and mounted:

```bash
./scripts/build-and-stage-prototype-v0.2.sh /run/media/$USER/LIBREELEC
sync
```

This compiles the overlay, merges it with the exact working `meson-gxm-q201.dtb` from the SD card, records SHA256 hashes, copies the final DTB next to the known-good base, and changes only `uEnv.ini`.

The final merged DTB can be checked with:

```bash
./scripts/verify-prototype-v0.2.sh
```
