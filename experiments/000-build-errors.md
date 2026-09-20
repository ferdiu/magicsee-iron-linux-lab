# Build-system notes

The first attempt was:

```text
make ARCH=arm64 arch/arm64/boot/dts/amlogic/meson-gxm-magicsee-iron-plus-bt.dtb
```

It failed because the sparse kernel checkout lacked `scripts/Kbuild.include`.

After adding build scripts, `make O=build ARCH=arm64 defconfig` failed because the sparse checkout also lacked `init/Kconfig`.

This is why the project uses a DT-only path rather than attempting a complete sparse kernel build:

```bash
./scripts/compile-dtb.sh patches/iron-plus-bt-only.dts
```
