# Experiment 006 — v0.2.2 overlay structural fix

Date: 2026-09-20

## Trigger

v0.2 overlay compiled but produced:

- `reg_format` warning for `ethernet-phy@0:reg`
- `reg_format` warning for the memory fragment `reg`
- `avoid_default_addr_size` warnings
- dependent `Failed prerequisite` warnings

## Root cause

The overlay fragment context did not declare the MDIO child's 1/0 address/size cells, and the memory override was unnecessary and was interpreted against the overlay-root 2/1 cell defaults.

## Fix

- Add `#address-cells = <1>; #size-cells = <0>;` to the `external_mdio` overlay fragment.
- Remove the memory `reg` overlay fragment; the proven base Q201 DT already exposes the observed 3 GiB memory.

## Deployment status

Deployed and hardware-verified (Ethernet, Bluetooth, Wi-Fi preservation —
see `experiments/008-ethernet-bt-confirmed.md`; GPU — see
`experiments/007-gpu-confirmed.md`).
