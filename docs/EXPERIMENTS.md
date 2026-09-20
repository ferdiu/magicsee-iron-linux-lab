# Experiment matrix

| ID | DT | Scope | Status |
|---|---|---|---|
| 001 | `meson-gxm-q201.dtb` | Baseline boot | DONE |
| 002 | `patches/iron-plus-bt-only.dts` | QCA9377 UART Bluetooth | READY TO COMPILE |
| 003 | `patches/iron-plus-ethernet-only.dts` | External RGMII PHY | READY TO COMPILE |
| 004 | `patches/iron-plus-prototype-v0.1.dts` | Wi-Fi + BT + Ethernet + GPU bring-up | READY TO DEPLOY |
| 005 | TBD | QCA9377 board data | DEFERRED |
| 006 | TBD | Mali power/timeouts | DEFERRED |

Never run 004 until 002 and 003 have independently been tested.
