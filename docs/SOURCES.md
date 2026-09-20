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

## Current binding / GPU research used for v0.1

- QCA9377 Bluetooth binding (current documentation, generated 2026-08):
  https://mjmwired.net/kernel/Documentation/devicetree/bindings/net/bluetooth/qcom,qca9377-bt.yaml
  Requires `compatible`, `clocks`, and `enable-gpios`; supports `max-speed`, `vddio-supply`, and `vddxo-supply`.
- Mainline QCA9377/Amlogic example:
  https://github.com/torvalds/linux/blob/master/arch/arm64/boot/dts/amlogic/meson-gxl-s905d-sml5442tw.dts
  Demonstrates `uart_A`, RTS/CTS, `qcom,qca9377-bt`, GPIOX_17, 2 Mbps and 32 kHz LPO.
- Mainline GXM Q200 external RGMII example:
  https://github.com/torvalds/linux/blob/master/arch/arm64/boot/dts/amlogic/meson-gxm-q200.dts
  Demonstrates external MDIO, external PHY at address 0, 1 Gbit, GPIOZ_14 reset and 2 ns TX delay.
- Mainline GXM common GPU:
  https://android.googlesource.com/kernel/common/+/125cfa0d4d143416ae217c26a72003baae93233d/arch/arm64/boot/dts/amlogic/meson-gxm.dtsi
  Provides the Mali-T820 node and 125..666 MHz OPP table at 950 mV.
- Recent S912 community observation:
  https://forum.armbian.com/profile/210159-dreamlayers/
  Reports that a dummy Mali regulator removes only the missing-regulator message while power-transition timeout faults can remain; this is why GPU v0.1 is explicitly a bring-up probe rather than a claimed final fix.

## v0.2 deployment rationale

- Current QCA9377 Bluetooth binding: https://mjmwired.net/kernel/Documentation/devicetree/bindings/net/bluetooth/qcom,qca9377-bt.yaml
- Current Amlogic QCA9377/UART example: https://raw.githubusercontent.com/torvalds/linux/master/arch/arm64/boot/dts/amlogic/meson-gxl-s905d-sml5442tw.dts
- Current upstream GXM Q200 external RGMII example: https://github.com/torvalds/linux/blob/master/arch/arm64/boot/dts/amlogic/meson-gxm-q200.dts

The current upstream Q200 DTS explicitly selects an external PHY for Ethernet, uses `phy-mode = "rgmii"`, `amlogic,tx-delay-ns = <2>`, and resets an external PHY with GPIOZ_14, 10 ms assertion and 80 ms deassertion. The current upstream Amlogic QCA9377 UART example uses UART A, RTS/CTS, `qcom,qca9377-bt`, GPIOX_17, 2 Mbps and a 32.768 kHz clock. citeturn792800search0turn165788view1

The current QCA9377 binding requires `compatible`, `clocks`, and `enable-gpios`; `max-speed` is accepted through serial-peripheral properties. citeturn165788view2

The current GXM common DT defines the Mali-T820 node and an OPP table at 950000 uV for 125, 250, 285, 400, 500 and 666 MHz. The v0.2 fixed regulator is therefore a diagnostic probe for the missing `mali` supply rather than a claim that the physical rail can be controlled. citeturn165788view3
