# Magicsee IRON+ combined prototype v0.1

Date: 2026-09-20

## Objective

One SD-card DTB containing the three currently actionable board-specific changes at once:

- Ethernet external RGMII PHY
- QCA9377 Bluetooth on UART A
- Mali/T820 regulator supply description

Wi-Fi remains the existing QCA9377 SDIO path, with one board-specific correction: the historical IRON+ tree identifies `GPIOX_6` as the WLAN power/enable line while `GPIOX_17` is the BT enable/reset line.

## Why these changes are evidence-backed

### Ethernet

The physical IRON+ is a 3 GiB / Gigabit S912 box and CoreELEC explicitly maps it to `gxm_q201_3g_1gbit`. The legacy board tree uses external RGMII Ethernet, `GPIOZ_14` for PHY reset, `GPIOZ_4` / `GPIOZ_5`, and the vendor Ethernet tuning values. The running modern generic Q201 DT instead binds `eth0` to the internal Meson GXL PHY at address 8, selects RMII, and exposes only 10/100 in `ethtool`.

The prototype uses the modern mainline external-MDIO/RGMII structure demonstrated by GXM Q200, but deliberately does **not** copy vendor-only `mc_val`, `cali_val`, or GPIOZ4/5 properties yet. The external PHY compatible is generic C22 so the real PHY can identify itself on MDIO. Exact PHY identity will be recorded after the first successful external-MDIO probe or PCB inspection.

### Bluetooth

The live generic Q201 DT has `uart_A` / `serial@84c0` disabled, only the AO debug UART is exposed, and no HCI controller appears. The kernel's `hci_uart` contains an alias for `qcom,qca9377-bt`. Current upstream Amlogic DTS examples use `uart_A`, RTS/CTS, `qcom,qca9377-bt`, 2 Mbps, `GPIOX_17` and a 32.768 kHz LPO clock. The current QCA9377 binding requires `compatible`, `clocks` and `enable-gpios`.

### Wi-Fi

The live box has a QCA9377 SDIO device (`0271:0701`) bound to `ath10k_sdio` and working as `wlan0`. The historical vendor Q201 tree identifies `GPIOX_6` as the Wi-Fi power-on line and `GPIOX_7` as the Wi-Fi interrupt pin; modern `sdio_pwrseq` is therefore corrected to use `GPIOX_6` while preserving the modern SDIO controller/IRQ description.

The missing `board-2.bin` match is not changed in v0.1 because Wi-Fi is already functional. It remains a later calibration investigation.

### GPU

The current GXM Mali node already has the correct modern `operating-points-v2` table at 125/250/285/400/500/666 MHz with 950 mV OPPs. Panfrost nevertheless logs `no regulator (mali) found` and then repeated GPU faults/power-transition timeouts. The prototype attaches a **fixed, always-on 950 mV software-modelled regulator** to `mali-supply`.

This is intentionally conservative: it does not drive a GPIO or change a physical rail. It tests whether the missing regulator dependency is part of the problem. Community S912 reports indicate that adding a dummy regulator removes the missing-regulator message but may not remove the shader/tiler/L2 power-timeout faults; therefore v0.1 must be considered a GPU bring-up probe, not a proven GPU fix.

## 3 GiB memory

The generic mainline Q20x common DTS historically models 2 GiB, but the **live LibreELEC DT from the physical IRON+ exposes**:

```dts
memory@0 {
    device_type = "memory";
    reg = <0x0 0x0 0x0 0xb8000000>;
};
```

The prototype explicitly overrides the inherited `/memory@0` node to preserve this observed 3 GiB configuration.

## What v0.1 does NOT change

- kernel image
- LibreELEC userspace
- eMMC contents
- HDMI/VPU/IR/USB configuration from Q201
- QCA9377 firmware files
- QCA9377 `board-2.bin` handling
- legacy vendor `mc_val` / `cali_val`
- legacy GPIOZ4/GPIOZ5 Ethernet tuning

## Expected first-boot evidence

Success would look like:

```text
eth0 -> RTL/generic Gigabit PHY -> rgmii -> link detected
wlan0 -> qca9377 -> ath10k_sdio -> working
hci0  -> qca9377 -> HCI UART -> working
panfrost -> no missing mali regulator; then check whether GPU faults continue
```

Do not consider the GPU fixed merely because the first `-ENODEV` regulator message disappears; verify 3D rendering and inspect `dmesg` for repeated GPU faults/timeouts.
