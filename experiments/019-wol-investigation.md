# Experiment 019 — Wake-on-LAN (Magic Packet from S5) investigation

**Date:** 2026-12-05
**Image:** LibreELEC 13 nightly on SD (kernel 7.3.4), `iron-plus.dtb`
**DTB:** n/a (analysis only — no DT change made)
**Status:** DONE — concluded: **S5 WoL is a hardware limitation, not fixable in software**

## Goal

Determine whether Wake-on-LAN (Magic Packet) from a complete power-off
(S5) is achievable on the IRON+, and if so via which path (GMAC PMT vs
RTL8211F PHY PME).

## Method

Offline driver/DT source analysis against the exact kernel generation
running on the box (7.3.x), plus decode of the stock Android eMMC DTB
(`artifacts/backups/iron-plus-emmc-stock-2026-12-02.img.gz`, FDT at
offset 0x2800000) and the vendor 3.14 kernel
(`LibreELEC/linux-amlogic@amlogic-3.14.y`).

## Findings

### 1. Live system state (SSH, kernel 7.3.4)

- MAC device `power/wakeup = enabled`; PHY device has **no**
  `power/wakeup` attribute.
- PHY (RTL8211F, `0x001cc916`) bound with `irq=POLL` — no interrupt
  attached; no `irq` sysfs file.
- `ethtool eth0`: `Supports Wake-on: ug`, `Wake-on: g` — this is the
  **GMAC (stmmac) PMT** capability, not PHY WoL (see finding 3).
- Live DT external-PHY node has **no `interrupts`, no `wakeup-source`**.
- dmesg: `IRQ eth_wake_irq not found`, `Wake-Up On Lan supported`.

### 2. WoL is only ever armed on suspend, never on poweroff (kernel 7.3)

- `drivers/net/ethernet/stmicro/stmmac/dwmac-meson8b.c`: the platform
  driver `meson8b_dwmac_driver` has `.pm = &stmmac_pltfr_pm_ops`
  (suspend/resume only) and **no `.shutdown` callback**.
- GMAC PMT registers (`stmmac_pmt()`) are programmed only from
  `stmmac_suspend()`.
- phylib (`phy_device.c`) and the Realtek driver have **no `.shutdown`**
  either.
- Consequence: on `poweroff` nothing arms WoL in either the MAC or the
  PHY. This alone explains why suspend-WoL partially works and S5-WoL
  does not.

### 3. PHY-level WoL is disabled by design without DT wake wiring

`drivers/net/phy/realtek/realtek_main.c` (7.3), `rtl8211f_probe()`:

```c
if (device_property_read_bool(dev, "wakeup-source") &&
    phy_interrupt_is_valid(phydev)) {
        device_set_wakeup_capable(dev, true);
        devm_pm_set_wake_irq(dev, phydev->irq);
}
```

`rtl8211f_get_wol()` reports `supported = 0` unless the PHY device is
wakeup-capable. PHY WoL therefore requires **both** a `wakeup-source`
property **and** a valid PHY interrupt in DT — i.e. a physically wired
PMEB/INT line from the RTL8211F to a wake-capable SoC GPIO.

### 4. No PMEB/INT wiring exists on this board

- **Stock Android DTB** (the ground truth for board wiring): ethernet
  node has `interrupts = <macirq>` only, **no PHY interrupt**, and
  **`wol = <0x00>`** — WoL explicitly disabled by the vendor.
- Legacy CoreELEC tree (`gxm_q201_3g_1gbit.dts`): same, no PHY
  interrupt, no wake IRQ.
- The mysterious `GPIOZ4_pin-gpios` / `GPIOZ5_pin-gpios` in the vendor
  DTS are **not** interrupts: the vendor 3.14 `dwmac-meson.c` only
  drives them low as outputs during the PHY reset sequence. Lead
  closed.

### 5. PHY power/receiver is dead in S5

- Ethernet port LED off and router reports no link after `poweroff`.
- No PHY shutdown code runs at poweroff, so the PHY would keep its
  last (linked) state if it were still powered. A WoL-armed RTL8211F
  keeps a low-power link (10/100) with the receiver alive. Link loss ⇒
  PHY rail is cut (or PHY held in reset) in S5. With the receiver dead,
  no Magic Packet can ever be detected — regardless of software.

## Conclusion

All three independent requirements for S5 WoL fail on this board:

1. **PHY standby power in S5** — absent (link dies at poweroff).
2. **Wake signal path to the AO domain** — absent (no PHY PMEB wiring,
   no `eth_wake_irq`; stock DTB disables WoL outright).
3. **Software arming at poweroff** — absent (no `.shutdown` anywhere in
   the stmmac/phylib/realtek path; arming happens only in suspend).

A DTS change cannot create standby power or missing PCB wiring, and the
project rules forbid guessing GPIOs without wiring evidence — of which
there is none (stock, CoreELEC and mainline sources all agree).
**S5 WoL is not achievable on the IRON+. WONTFIX — hardware.**

## What does work / alternatives

- **Wake from suspend**: Magic Packet does trigger a wake from suspend
  (GMAC PMT path armed by `stmmac_suspend()`), but resume is unreliable
  (system may stay unresponsive). If suspend-WoL is ever wanted as a
  supported mode, the resume hang is the thing to debug — separate
  effort, out of scope here.
- **IR remote power-on** remains the vendor-intended wake mechanism
  (AO domain).

## Evidence archive

- Stock DTB extract: `/tmp/opencode/wol-stock/stock.dts` (not committed;
  reproducible from `artifacts/backups/*img.gz`, FDT at 0x2800000).
- Kernel sources analysed: torvalds/linux v7.3 `stmmac_main.c`,
  `stmmac_platform.c`, `dwmac-meson8b.c`, `drivers/net/phy/realtek/`;
  LibreELEC/linux-amlogic amlogic-3.14.y `dwmac-meson.c`,
  `stmmac_main.c` (vendor WoL debug code present but gated by
  `wol = <0>`).
