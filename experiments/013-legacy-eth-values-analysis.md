# Experiment 013 — Legacy Ethernet GPIOZ_4/GPIOZ_5 and timing/calibration values

Date: 2026-12-02

## Trigger

ROADMAP Phase 2 open optional item: "Determine whether GPIOZ_4/GPIOZ_5 and
legacy timing/calibration values are required (optional; current overlay
works without them)."

## Source material

CoreELEC legacy IRON+ tree `gxm_q201_3g_1gbit.dts` (pinned at
`config/coreelec-dt-commit.txt`, snapshot in
`artifacts/source-snapshots/coreelec-device-trees/`):

```dts
&ethmac {
	compatible = "amlogic, gxbb-rgmii-dwmac";
	phy-mode= "rgmii";
	pinctrl-names = "external_eth_pins";
	pinctrl-0 = <&external_eth_pins>;
	rst_pin-gpios = <&gpio GPIOZ_14 0>;
	GPIOZ4_pin-gpios = <&gpio GPIOZ_4 0>;
	GPIOZ5_pin-gpios = <&gpio GPIOZ_5 0>;
	mc_val = <0x1621>;
	cali_val = <0x20000>;
	internal_phy=<0>;
};
```

## Analysis

All three extras are properties of Amlogic's **vendor/downstream dwmac
driver** (Android/bsp kernels), not of the mainline `dwmac-meson8b` glue:

- `mc_val` / `cali_val` are vendor RGMII timing/calibration register values.
  Mainline has no binding for them; the mainline replacement is
  `amlogic,tx-delay-ns` (a documented, generic property). Our DT uses
  `amlogic,tx-delay-ns = <2>`, the same value other mainline Meson RGMII
  boards use.
- `GPIOZ4_pin-gpios` / `GPIOZ5_pin-gpios` are vendor pin-control GPIOs the
  downstream driver toggles directly. In mainline, RGMII pin muxing is
  described declaratively via pinctrl; the v1.0/overlay DT uses
  `pinctrl-0 = <&eth_pins>`, which already covers the RGMII pins.
- `rst_pin-gpios` = GPIOZ_14 was carried over (as the standard
  `reset-gpios` on the PHY node) — the only legacy extra that maps to a
  mainline concept.
- `internal_phy=<0>` is a vendor selector; mainline expresses this by
  pointing `phy-handle` at the external PHY node (our DT does).

## Conclusion

**Not required.** Evidence is empirical, not just analytical: experiment 009
booted with the v1.0 DT containing none of these and the link came up at
1000 Mb/s with traffic (and experiments 005–008 had shown the same for the
overlay path). If link instability ever appears (CRC errors, renegotiation),
the fallback tuning knob is `amlogic,tx-delay-ns` (try the values implied
by the vendor calibration, e.g. different delay in ns), not vendor register
writes.

No DT change made. Closes the ROADMAP Phase 2 optional item.
