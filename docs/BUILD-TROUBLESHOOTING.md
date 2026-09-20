# DT-only build troubleshooting

## Do not run `make defconfig`

The first attempted build used a sparse Linux checkout containing the Amlogic DTS subtree and then ran:

```text
make O=build ARCH=arm64 defconfig
```

It failed because Kconfig source such as `init/Kconfig` was not part of the sparse checkout. That is expected and irrelevant to DT-only work.

A previous attempt also failed earlier because `scripts/Kbuild.include` was missing.

The current workflow intentionally avoids full Kbuild configuration. Use:

```bash
./scripts/fetch-upstreams.sh
./scripts/compile-dtb.sh patches/iron-plus-bt-only.dts
```

The standalone compiler invokes the C preprocessor with Linux DTS include paths and then `dtc` directly.
