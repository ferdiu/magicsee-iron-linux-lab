# Candidate modern DTs for Magicsee IRON+

These files are experimental and have not yet been boot-tested:

- `patches/iron-plus-bt-only.dts`
- `patches/iron-plus-ethernet-only.dts`
- `patches/iron-plus-combined.dts`

## BT-only hypothesis

The live generic Q201 DT leaves `uart_A` (`serial@84c0`) disabled. The kernel contains the QCA9377 UART support (`qcom,qca9377-bt`) inside `hci_uart`. Historical Q201 evidence points to `GPIOX_17` for BT enable/reset. Current Amlogic QCA9377 examples use `uart_A`, RTS/CTS, 2 Mbps, the 32-kHz LPO clock and `GPIOX_17`.

## Ethernet-only hypothesis

The running generic Q201 DT uses the Q201 internal PHY at MDIO address 8, `rmii`, and exposes only 10/100. The exact historical IRON+ tree instead uses an external RGMII PHY and `GPIOZ_14` PHY reset. Upstream GXM Q200 demonstrates a modern external-MDIO/RGMII binding pattern. The experimental DT starts with that modern pattern and deliberately omits old vendor timing/calibration properties until testing proves they are needed.

## Combined

A single combined prototype is now available because the user requested one SD deployment rather than multiple card swaps. It intentionally preserves the known-good Q201 base and layers the evidence-backed BT/Ethernet changes plus an experimental fixed 950 mV Mali supply. Individual candidates remain available for regression isolation if the combined boot exposes a problem.

## Explicit unknowns

- exact PHY chip on the IRON+ PCB
- exact motherboard revision
- whether `GPIOZ_4` / `GPIOZ_5` need explicit control
- whether legacy `mc_val` / `cali_val` are required on modern Linux
- exact QCA9377 board-data/calibration requirement
- exact Bluetooth enable polarity and UART wiring on this board revision
- Mali regulator/OPP/power setup
