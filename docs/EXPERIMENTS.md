# Experiment matrix

| ID | DT | Scope | Status |
|---|---|---|---|
| 001 | `meson-gxm-q201.dtb` | Baseline boot | DONE |
| 002 | `patches/iron-plus-bt-only.dts` | QCA9377 UART Bluetooth | READY TO COMPILE |
| 003 | `patches/iron-plus-ethernet-only.dts` | External RGMII PHY | READY TO COMPILE |
| 004 | `patches/iron-plus-combined.dts` | BT + Ethernet | DEFERRED |
| 005 | TBD | QCA9377 board data | DEFERRED |
| 006 | TBD | Mali regulator/OPP | DEFERRED |

Never run 004 until 002 and 003 have independently been tested.
