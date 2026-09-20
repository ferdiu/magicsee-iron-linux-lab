# Experiment 004 — combined prototype v0.1

Status: READY TO DEPLOY FROM SD / NOT YET HARDWARE-TESTED

Candidate:

```text
patches/iron-plus-prototype-v0.1.dts
```

Changes combined in one boot:

1. Preserve observed 3 GiB memory exposure.
2. Use GPIOX_6 for the QCA9377 SDIO/WLAN power sequence.
3. Enable UART A and enumerate QCA9377 Bluetooth on GPIOX_17 + 32 kHz LPO.
4. Replace internal RMII PHY with external RGMII Gigabit PHY on the IRON+ external-MDIO topology.
5. Bind a fixed 950 mV software-modelled supply to the GXM Mali node.

## Build

```bash
./scripts/fetch-upstreams.sh
./scripts/compile-prototype.sh
```

No `make defconfig` is required for DT-only work.

## Inspect

```bash
./scripts/verify-dtb.sh artifacts/dtb/iron-plus-prototype-v0.1.dtb
```

## Stage on an already-written LibreELEC SD card

```bash
./scripts/stage-prototype.sh /run/media/$USER/LIBREELEC
sync
```

The stage script copies the prototype DTB, backs up `uEnv.ini`, and changes only the `dtb_name=` line. It does not write a disk image or access eMMC.

## Rollback

```bash
./scripts/rollback-uenv.sh /run/media/$USER/LIBREELEC
```

The original known-good `meson-gxm-q201.dtb` remains on the SD card. If the prototype does not boot, restore `uEnv.ini` from its backup or select the original DTB.

## Post-boot checks

```bash
uname -a
cat /proc/device-tree/model
ip -br link
ethtool eth0
bluetoothctl show
ls -l /sys/class/bluetooth
dmesg | grep -Ei 'dwmac|eth|phy|mdio|rgmii|rmii|qca9377|ath10k|bluetooth|hci|panfrost|mali'
```

Then test:

- Ethernet with a known-good Gigabit switch/cable.
- Bluetooth discovery with a known Bluetooth peripheral.
- Wi-Fi remains associated after the GPIOX_6 SDIO power-sequence change.
- Kodi/video/3D workload while observing whether Panfrost faults persist.
