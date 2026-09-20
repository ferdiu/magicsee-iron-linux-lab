# Experiment matrix

| ID | DT | Scope | Status |
|---|---|---|---|
| 001 | `meson-gxm-q201.dtb` | Baseline boot | DONE |
| 002 | `patches/iron-plus-bt-only.dts` | QCA9377 UART Bluetooth | READY TO COMPILE |
| 003 | `patches/iron-plus-ethernet-only.dts` | External RGMII PHY | READY TO COMPILE |
| 004 | `patches/iron-plus-prototype-v0.1.dts` | Wi-Fi + BT + Ethernet + GPU bring-up | READY TO DEPLOY |
| 005 | TBD | QCA9377 board data | DEFERRED |
| 006 | `patches/iron-plus-prototype-v0.2-overlay.dts` | v0.2.2 overlay structural fix (cell-size warnings) | DONE |
| 007 | `patches/iron-plus-prototype-v0.2-overlay.dts` | GPU (Panfrost/Mali-T820) functional verification | DONE |

Never run 004 until 002 and 003 have independently been tested.

Note: 006 was originally reserved above for "Mali power/timeouts"; the
overlay structural fix landed under that ID instead (see
`experiments/006-prototype-v0.2.2-overlay-fix.md`). GPU verification itself
is 007.
