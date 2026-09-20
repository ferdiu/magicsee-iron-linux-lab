# Experiment 001 — modern generic Q201 baseline

Date: 2026-09-20

## Configuration

- Box: Magicsee IRON+
- Image: LibreELEC 12.2.1 official AMLGX `box`
- Kernel: 6.16.0-rc3
- DTB: `meson-gxm-q201.dtb`
- Boot medium: microSD
- eMMC writes: **none**

## Result

**BOOT SUCCESSFUL.** Kodi/LibreELEC reaches a usable system, Wi-Fi works and SSH works.

### Works

- CPU/S912/GXM
- ~2.878 GB MemTotal
- microSD
- eMMC detection
- HDMI TX + Meson DRM
- USB
- IR receiver
- QCA9377 Wi-Fi via `ath10k_sdio`

### Does not work

- Ethernet link on physical Gigabit port
- Bluetooth HCI

### Anomalies

- QCA9377 `board-2.bin` lookup fails but Wi-Fi still works.
- Panfrost has missing Mali regulator and repeated GPU faults/power-transition timeouts.

## Key kernel lines

```text
meson8b-dwmac c9410000.ethernet eth0: PHY [mdio_mux-0.1:08] driver [Meson GXL Internal PHY]
meson8b-dwmac c9410000.ethernet eth0: configuring for phy/rmii link mode
ath10k_sdio mmc2:0001:1: qca9377 hw1.1 sdio target 0x05020001
ath10k_sdio mmc2:0001:1: failed to fetch board data ... board-2.bin
panfrost d00c0000.gpu: error -ENODEV: _opp_set_regulators: no regulator (mali) found
panfrost d00c0000.gpu: GPU Fault ... JOB_BUS_FAULT
```

## Conclusion

The generic modern Q201 DT is a valid boot baseline but is not board-correct for Ethernet/BT on the IRON+. The next experiments should modify one subsystem at a time.
