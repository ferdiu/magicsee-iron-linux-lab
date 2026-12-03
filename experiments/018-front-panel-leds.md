# Experiment 018 — Front-panel LEDs (gpio-leds from stock `sysled` node)

**Date:** 2026-12-03
**Image:** le-12.95.1-build2 CI image on SD (LE 12.95.1 / kernel 7.3.4)
**DTB:** artifacts/dtb/iron-plus.dtb with new `leds` node
**Status:** DONE — hardware-validated

## Goal

Close the last ROADMAP Phase 7 item: decode the stock Android DTB
`sysled` node and expose the two front-panel LEDs as proper
`gpio-leds`.

## Decoding the vendor node

Stock eMMC DTB (backup of 2026-12-02, offsets 0x2800000/0x2840000,
identical in both):

```
sysled {
    compatible = "amlogic, sysled";
    led_gpio   = <0x35 0x4a 0x00>;
    led_gpio_1 = <0x36 0x09 0x01>;
};
```

The vendor driver (`drivers/amlogic/led/aml_led_sys.c` in the Amlogic
3.14 kernel) reads it with `of_get_named_gpiod_flags(node, "led_gpio",
0, NULL)` — so the cells are a normal phandle GPIO specifier in
compiled form:

- cell 0 = controller phandle: 0x35 = `banks@c11080b0` (main periphs
  banks), 0x36 = `ao-bank@c1108030` (aobus banks)
- cell 1 = pin index: 0x4a = 74 = **GPIODV_25**, 0x09 = **GPIOAO_9**
- cell 2 = flags: 0 = ACTIVE_HIGH, 1 = ACTIVE_LOW

Cross-checked against the 3.14 vendor header
(`include/dt-bindings/gpio/gxl.h`) and the LibreELEC `gxm_q201_2g.dts`
sysled entry (`<&gpio GPIODV_24 GPIO_ACTIVE_HIGH>` — a Q201 sibling
uses a neighbouring DV pin).

## Hardware measurement (decisive)

Drove both pins via sysfs (mainline linear numbering: aobus-banks
base 512 → GPIOAO_9 = 521; periphs-banks base 523 → GPIODV_25 = 597):

| Pin | LED | Vendor flag | Measured polarity |
|-----|-----|-------------|-------------------|
| GPIOAO_9 (521) | blue, main "device on" | ACTIVE_LOW | **1 = ON (active HIGH)** |
| GPIODV_25 (597) | red, secondary | ACTIVE_HIGH | 1 = ON (active HIGH) |

The vendor active-low flag on GPIOAO_9 does NOT match the hardware —
both LEDs are active-high. Both on together = violet (supported).

## Implementation

- `patches/iron-plus.dts`: `leds { compatible = "gpio-leds"; }` with
  `iron-plus:blue:power` (GPIOAO_9, default-on) and
  `iron-plus:red:aux` (GPIODV_25, off).
- Network-state machine per user spec (kernel triggers alone can't
  express it): `artifacts/led-status/` holds `iron-led-status.sh` +
  oneshot service + 5 s timer mapping `connmanctl state` to LEDs:
  - `online` → blue + red (violet) = connected
  - `ready`/`association`/`configuration` → blue only = connecting
  - `idle`/`failure`/`offline` → red only = no connection
  - boot (before the timer first runs) → blue (DT default-on)
- CI: `scripts/ci/inject-image.sh` installs script + units + the
  multi-user.target.wants enablement symlink; `verify-image.sh`
  extended (existence, executable bit, enablement symlink);
  `detect-latest-le.sh` state key now also hashes
  `artifacts/led-status/`.

## Validation

- DTB deployed to /flash (pre-LED DTB backed up on the box as
  /storage/meson-gxm-magicsee-iron-plus.dtb.pre-leds), reboot:
  both LED class devices registered, blue lit via default-on.
- Helper installed on the live box: `systemctl enable --now
  iron-led-status.timer` → active; with `State = online` measured
  blue=1 red=1 (violet on the panel).

## Follow-ups

- Next CI build (state key changed) ships the LEDs + helper
  preinstalled.
