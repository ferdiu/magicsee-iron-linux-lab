# Experiment 008 — Ethernet + Bluetooth hardware confirmation

Date: 2026-09-20 (retroactive record)

## Trigger

The v0.2.2 overlay (`patches/iron-plus-prototype-v0.2-overlay.dts`, fixed in
experiment 006) was deployed to the SD card and booted on the physical
Magicsee IRON+. GPU verification was split out into experiment 007; this
entry records the Ethernet and Bluetooth results from the same deployment,
which were verified on hardware but not written down at the time.

## What was deployed

Single merged DTB produced by `scripts/build-and-stage-prototype-v0.2.sh`:
base `meson-gxm-q201.dtb` from the official LibreELEC 12.2.1 AMLGX image +
v0.2.2 overlay (external RGMII PHY fragment, `uart_A` + QCA9377-BT fragment,
Wi-Fi power GPIO, fixed 950 mV `mali-supply`). Booted from SD; eMMC
untouched.

## Results (hardware-verified)

- **Ethernet: works.** The external RGMII PHY fragment fixed the baseline
  failure mode (Ethernet binding to the Q201's internal RMII PHY). Link and
  traffic confirmed on the physical board.
- **Bluetooth: works.** The `uart_A` + QCA9377-BT fragment fixed the
  baseline "no HCI" state; the QCA9377 Bluetooth function enumerates on the
  physical board.
- **Wi-Fi: preserved.** QCA9377 SDIO Wi-Fi still associates to an AP (the
  ath10k `board-2.bin` "no matching board data" warning persists — tracked
  separately as Phase 4 / experiment 005 territory; Wi-Fi works regardless).

Raw logs from these sessions were not preserved; the conclusions above are
recorded from the hardware testing session and match `README.md` "Current
state" and `config/prototype-state.txt`. No MAC addresses, BSSIDs, or serial
numbers were recorded, per lab policy.

## Conclusion

Ethernet and Bluetooth are confirmed working on the physical IRON+ with the
v0.2.2 overlay. Combined with experiment 007 (GPU), all v0.2.x overlay goals
are hardware-verified. The subsystem-only candidates (experiments 002/003)
are superseded as bring-up vehicles; they remain in `patches/` only as
regression-isolation material if a future combined-DT change breaks one
subsystem.

## Deployment status

Deployed and hardware-verified. v0.2.2 overlay retained as-is. Next
candidate for promotion: fold the validated overlay fragments into a stable
standalone IRON+ board DTS (ROADMAP Phase 3 / "promote working parts").
