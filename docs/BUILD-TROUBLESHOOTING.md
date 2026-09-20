# Build troubleshooting

## `scripts/Kbuild.include` or `init/Kconfig` missing

The first Linux checkout was sparse. Kbuild expects the full kernel build infrastructure. **Do not run `make defconfig` for the DT-only lab.** v0.2 uses standalone `dtc` + `fdtoverlay`, so a full kernel checkout is no longer required for the deployment artifact.

## `dtc` decompile warnings

Warnings such as `unit_address_vs_reg`, `simple_bus_reg`, and an invalid `__symbols__` size when decompiling an already-compiled DTB are not by themselves evidence that the input DTB is invalid. The DTB can be usable even though the textual reconstruction is not a byte-for-byte source representation. Validate the compiled artifact and, most importantly, boot it on the board.

## `fdtoverlay` cannot resolve a target

The overlay expects these symbols from the working Q201 base DTB:

```text
sdio_pwrseq
ethmac
external_mdio
eth_pins
uart_A
uart_a_pins
uart_a_cts_rts_pins
wifi32k
mali
gpio
```

The physical live Q201 DT has these labels/symbol paths. If a future LibreELEC release changes the base DTB symbols, regenerate the target mapping from that release instead of applying an old overlay blindly.

## Why v0.2 uses an overlay

The user's first attempt to build a DTB with Linux Kbuild failed because the lab's sparse kernel checkout did not contain the full Kbuild source tree. A DT overlay does not need a full kernel configuration or kernel build. The v0.2 overlay is compiled with `dtc` and merged with the already-known-good Q201 DTB using `fdtoverlay`.


## 2026-09-20: v0.2 overlay syntax error

`dtc` reported a syntax error at `fragment@0`. The cause was that overlay `fragment@N` nodes were placed at the DTS top level. Device-tree overlays require those fragments to be children of the root `/ { ... };` node.

The same draft also used incorrect numeric GXL GPIO offsets. Upstream Meson GXL defines GPIOX_6 as global 85 and GPIOX_17 as global 96. The live IRON+ DT showed `<&gpio 0x55 ...>` for the SDIO power sequence, confirming GPIOX_6=85. The corrected overlay uses symbolic `meson-gxl-gpio.h` names and does not rewrite the working SDIO reset.


## Do not deploy the superseded draft

The original broken v0.2 checkout should not be staged. After obtaining the corrected repository commit, rebuild the overlay from source:

```bash
./scripts/compile-prototype-v0.2.2.sh
./scripts/apply-prototype-v0.2.2.sh /run/media/$USER/LIBREELEC/amlogic/meson-gxm-q201.dtb
./scripts/verify-prototype-v0.2.2.sh
./scripts/stage-prototype-v0.2.2.sh /run/media/$USER/LIBREELEC
sync
```

The known-good `meson-gxm-q201.dtb` remains untouched.
