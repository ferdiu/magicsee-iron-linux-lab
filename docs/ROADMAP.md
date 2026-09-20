
## Build note

For DTB-only experimentation we do **not** need `defconfig` or a configured full kernel build. `scripts/compile-dtb.sh` preprocesses the DTS with the Linux include paths and invokes `dtc` directly. This keeps the development checkout small and avoids downloading the entire Linux source tree.
