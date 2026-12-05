# Experiment matrix

| ID | DT | Scope | Status |
|---|---|---|---|
| 001 | `meson-gxm-q201.dtb` | Baseline boot | DONE |
| 002 | `patches/iron-plus-bt-only.dts` | QCA9377 UART Bluetooth | READY TO COMPILE |
| 003 | `patches/iron-plus-ethernet-only.dts` | External RGMII PHY | READY TO COMPILE |
| 004 | `patches/iron-plus-prototype-v0.1.dts` | Wi-Fi + BT + Ethernet + GPU bring-up | READY TO DEPLOY |
| 005 | TBD | QCA9377 board data | SUPERSEDED by 010 |
| 006 | `patches/iron-plus-prototype-v0.2-overlay.dts` | v0.2.2 overlay structural fix (cell-size warnings) | DONE |
| 007 | `patches/iron-plus-prototype-v0.2-overlay.dts` | GPU (Panfrost/Mali-T820) functional verification | DONE |
| 008 | `patches/iron-plus-prototype-v0.2-overlay.dts` | Ethernet + Bluetooth hardware confirmation | DONE |
| 009 | `patches/iron-plus.dts` | Stable standalone board DTS v1.0 (canonical) | DONE |
| 010 | n/a (offline firmware analysis) | QCA9377 board-2.bin contents (Phase 4) | DONE |
| 011 | n/a (live diagnostics + backup analysis) | HEVC 10-bit HW decode hangs SoC / meson-vdec root cause | DONE |
| 013 | legacy CoreELEC `gxm_q201_3g_1gbit.dts` | GPIOZ_4/5 + legacy timing/calibration analysis (no DT change) | DONE |
| 012 | SD card (LibreELEC 13 nightly 2026-11-13, kernel 7.3.4) | LE 13 probe of LibreELEC-Amlogic.aarch64-13.0-nightly-20261113-23b6180 via `/storage/.update` (preserves DTB staging + /storage) | BOOT OK, NO REGRESSION — meson-vdec issues FIXED |
| 014 | stock eMMC backup (offline) | Fn-Link 8223A-SR board data extraction + SDIO board-2 candidate | VALIDATED + PERSISTENT |
| 015 | IR remote (LE 13 nightly) | full NEC keymap + Kodi bindings; extended evdev keycodes dropped by Kodi root-caused | DONE, PERSISTENT + AUTOMATED INSTALL |
| 016 | browsers via flatpak addon (LE 13 nightly) | GPU acceleration viability (unrelated/performance note) | NOT VIABLE — software rendering only |
| 017 | n/a (GitHub Actions image CI) | Ready-to-flash customized LE image CI: weekly detect/build/publish as prerelease VALIDATED — CI + hardware flash PASS (build2 on SD) |
| 018 | stock eMMC DTB `sysled` decode + sysfs probing | gpio-leds: blue GPIOAO_9 + red GPIODV_25 (both active-high); connman LED status helper | DONE — hardware-validated, in DT + CI |
| 019 | n/a (source analysis + stock DTB decode) | S5 Wake-on-LAN feasibility | DONE — WONTFIX: hardware limitation (no PHY standby power, no PMEB wiring, stock `wol = <0>`; WoL armed only on suspend) |

002/003 were never run as standalone boot tests: the combined v0.2.2 overlay
was validated on hardware first (008), making them moot as bring-up vehicles.
They remain in `patches/` as regression-isolation material only. The "never
run 004 before 002/003" ordering rule is hereby retired — 004 itself is also
superseded by the v0.2.2 overlay path.

Note: 006 was originally reserved above for "Mali power/timeouts"; the
overlay structural fix landed under that ID instead (see
`experiments/006-prototype-v0.2.2-overlay-fix.md`). GPU verification itself
is 007.
