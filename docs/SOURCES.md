# Primary sources

Research baseline date: 2026-09-20.

## LibreELEC

- Amlogic downloads: https://libreelec.tv/downloads/amlogic/
- Amlogic hardware documentation: https://wiki.libreelec.tv/hardware/amlogic
- Release 12.2.1: https://github.com/LibreELEC/LibreELEC.tv/releases/tag/12.2.1
- Official image used: `LibreELEC-AMLGX.aarch64-12.2.1-box.img.gz`

## Exact historical Magicsee/CoreELEC board tree

- CoreELEC device-tree repo: https://github.com/CoreELEC/device-trees-amlogic
- Exact tree: https://raw.githubusercontent.com/CoreELEC/device-trees-amlogic/master/gxm_q201_3g_1gbit.dts
- Parent: https://raw.githubusercontent.com/CoreELEC/device-trees-amlogic/master/gxm_q201_3g.dts

The exact historical tree identifies the 3 GiB / Gigabit configuration and uses an external RGMII PHY, `GPIOZ_14` for PHY reset, and board-specific Ethernet pin/adjustment properties.

## Mainline Linux

- Linux source: https://github.com/torvalds/linux
- Generic Q201: https://raw.githubusercontent.com/torvalds/linux/master/arch/arm64/boot/dts/amlogic/meson-gxm-q201.dts
- GXM Q200 external PHY example: https://raw.githubusercontent.com/torvalds/linux/master/arch/arm64/boot/dts/amlogic/meson-gxm-q200.dts
- QCA9377 Bluetooth example: https://raw.githubusercontent.com/torvalds/linux/master/arch/arm64/boot/dts/amlogic/meson-gxl-s905d-sml5442tw.dts
- ath10k firmware docs: https://wireless.docs.kernel.org/en/latest/en/users/drivers/ath10k/firmware.html

## Hardware / module

- Fn-Link 8223A-SR: https://www.fn-link.com/amp/8223A-SR-Wi-Fi-Module-pd47636492.html

The research identified the radio as QCA9377-family. The live system independently confirms the SDIO device ID `sdio:c00v0271d0701` and `ath10k_sdio` binding.
