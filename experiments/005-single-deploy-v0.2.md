# Experiment 005 — single-deploy combined prototype v0.2

Status: READY / NOT YET HARDWARE-TESTED

## Base

Official LibreELEC 12.2.1 AMLGX box image.

Known-good base DTB:

`amlogic/meson-gxm-q201.dtb`

Physical baseline already confirmed:

- GXM/S912 Rev 22:a
- ~2.88 GiB exposed
- SD and eMMC detected
- HDMI/DRM/USB/IR working
- QCA9377 SDIO Wi-Fi working
- Ethernet bound incorrectly to internal RMII PHY
- Bluetooth UART A disabled / no HCI
- Panfrost Mali-T820 probes but faults

## Prototype

`patches/iron-plus-prototype-v0.2.2-overlay.dts`

Applied offline to the working base DTB.

## Test hypothesis

One SD boot should attempt all outstanding hardware fixes simultaneously:

```text
QCA9377 Wi-Fi       -> GPIOX_6 SDIO power sequence
QCA9377 Bluetooth   -> UART_A + GPIOX_17 + 32K LPO
Gigabit Ethernet    -> external MDIO PHY + RGMII + GPIOZ_14 reset
Mali-T820           -> existing GXM OPP + 950mV software supply
```

## Success criteria

| Subsystem | Success evidence |
|---|---|
| Wi-Fi | wlan0 remains associated / SSH works |
| Bluetooth | hci0 exists and bluetoothctl sees controller |
| Ethernet | eth0 detects 1000Base-T / link comes up |
| GPU | no missing `mali` regulator and no recurring GPU faults during Kodi/3D workload |

## Failure handling

Keep the SD card intact. Use `rollback-uenv-v0.2.sh` or manually restore the `uEnv.ini.q201-working-v0.2` backup. Do not touch eMMC.
