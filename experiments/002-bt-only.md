# Experiment 002 — Bluetooth-only candidate

Status: READY TO COMPILE / NOT YET BOOT-TESTED

Candidate: `patches/iron-plus-bt-only.dts`

Hypothesis: the QCA9377 Bluetooth UART is physically wired to `uart_A`, uses GPIOX_17 as enable/reset, and needs the 32 kHz LPO clock. The current generic DT leaves `uart_A` disabled, explaining the absence of an HCI controller.

Procedure:

```bash
./scripts/fetch-upstreams.sh
./scripts/compile-dtb.sh patches/iron-plus-bt-only.dts
./scripts/verify-dtb.sh artifacts/dtb/iron-plus-bt-only.dtb
```

Then copy only the resulting DTB to the LibreELEC BOOT partition and set `dtb_name` in `uEnv.ini`. Keep `meson-gxm-q201.dtb` intact as the fallback.

After boot:

```bash
dmesg | grep -Ei 'bluetooth|hci|qca|uart'
bluetoothctl show
hciconfig -a
ls -l /sys/class/bluetooth
```
