# Candidate modern DTs for Magicsee IRON+

Date: 2026-09-20

These are **experimental source overlays** against modern `meson-gxm-q201.dts`. They are not claimed hardware-correct until tested.

## BT-only candidate

`patches/iron-plus-bt-only.dts`

Evidence:
- live DT has `/soc/bus@c1100000/serial@84c0` (`uart_A`) disabled;
- the running kernel exposes QCA9377 Wi-Fi over SDIO;
- legacy Q201 vendor tree declares BT reset on `GPIOX_17`;
- current upstream Amlogic DTS examples use `qcom,qca9377-bt`, `uart_A`, `GPIOX_17`, RTS/CTS, 2 Mbps, and `wifi32k`.

## Ethernet-only candidate

`patches/iron-plus-ethernet-only.dts`

Evidence:
- live system binds `eth0` to `Meson GXL Internal PHY` at MDIO mux bus `mdio@1:08` and configures RMII;
- exact historical IRON+ tree instead selects external RGMII and uses GPIOZ_14 as PHY reset;
- current upstream GXM Q200 uses the same external-MDIO/RGMII pattern and GPIOZ_14 reset, with an external PHY at address 0 and 1000-Mbit capability.

The external PHY *part number is still unknown*. Therefore the candidate deliberately uses a generic `ethernet-phy` node rather than claiming RTL8211F. The first physical test will tell us whether MDIO address 0 responds and whether the link comes up. If not, the board PHY and reset wiring need to be identified.

## Combined candidate

`patches/iron-plus-combined.dts` merges the two above. Use only after the individual tests to preserve causal attribution.

## Not yet included

- legacy `GPIOZ_4` / `GPIOZ_5` properties
- legacy `mc_val` / `cali_val`
- exact Ethernet interrupt wiring
- QCA9377 `board-2.bin` fix
- Mali regulator/OPP fixes

Those require additional evidence and should not be copied from the old 3.14 tree blindly.
