# Magicsee IRON+ Linux Lab

> This box runs LibreELEC from a microSD card in happy daily use, with everything documented here confirmed working on real hardware. I never flashed anything to the internal eMMC and neither should you: after the first boot from SD, the board keeps the SD card as its default boot device, so there is no need to risk the internal storage.

A reproducible research/bring-up repository for running modern Linux/LibreELEC on the Magicsee IRON+ (Amlogic S912 / Meson GXM, 3 GiB RAM, 32 GiB-class eMMC, Gigabit Ethernet, QCA9377-family Wi-Fi/Bluetooth).

> This is an independent, community-driven hardware research project.
>
> It is not affiliated with, endorsed by, or associated with
> Magicsee, Amlogic, LibreELEC, CoreELEC, or their respective partners.
>
> All observations were collected from hardware owned
> and operated by the author.

## Current state (2026-09-20, updated 2026-12-03)

**2026-12-03 update:** the ready-to-flash image CI is fully validated
(offline + on hardware, experiments/017) and the front-panel LEDs are
done (experiment 018): blue + red decoded from the stock Android DTB,
driven by `gpio-leds`, with a connman status helper giving
violet = online, blue = connecting, red = no connection.


**2026-12-02 update:** the stable standalone board DTS v1.0
(`patches/iron-plus.dts`) is built, proven semantically equivalent to the
validated v0.2.2 overlay result, and **hardware-verified** (full checklist
in `experiments/009-stable-board-dts.md`: 1 Gbit Ethernet, BT `hci0`,
Wi-Fi associated, Panfrost GL_RENDERER, MemTotal ~2.88 GB). It is now the
canonical artifact; the overlay pipeline is kept intact.

**2026-12-02 (evening):** LibreELEC 13 probe — the box is now running
**LibreELEC-Amlogic.aarch64-13.0-nightly-20261113-23b6180** (kernel 7.3.4,
flashed via `/storage/.update` while preserving the staged v1.0 DTB and
`/storage`). Everything validated working: Ethernet, Wi-Fi (with the
persistent Fn-Link board-2 entry from experiment 014), Bluetooth, Panfrost,
and — most importantly — **both confirmed meson-vdec bugs are fixed**
(seek corruption + 10-bit HEVC SoC hang), with a clean dmesg and the
Panfrost log spam gone. Details in `experiments/012-nightly-probe.md`.

The exact retail target is historically represented by the CoreELEC Amlogic device tree `gxm_q201_3g_1gbit.dts`. We have successfully booted the **official LibreELEC 12.2.1 AMLGX box image** from microSD using the modern upstream-style `meson-gxm-q201.dtb`, with the internal eMMC left untouched.

Observed on the real IRON+ hardware:

- S912/GXM boots Linux 6.16.0-rc3.
- 3 GiB-class RAM is exposed (~2.878 GB MemTotal).
- microSD works.
- Internal eMMC works and is visible as ~29.1 GiB HS200; it was not modified.
- HDMI TX + Meson DRM initialize and the Kodi UI boots.
- USB works.
- Amlogic IR receiver initializes.
- QCA9377 SDIO Wi-Fi works and associates to an AP.
- Ethernet: **fixed** by the v0.2.2 overlay's external RGMII PHY fragment.
- Bluetooth: **fixed** by the v0.2.2 overlay's `uart_A` + QCA9377-BT fragment.
- QCA9377 firmware loads; ath10k reports no matching `board-2.bin` entry — investigated (Phase 4 / experiment 010): the file ships **zero SDIO entries** upstream, so the generic `board.bin` fallback is used. Wi-Fi works; cosmetic warning. Optional Fn-Link calibration entry (experiment 014): see `docs/WIFI-BOARD2.md`.
- GPU: **confirmed working**. The v0.2.2 overlay's fixed `mali-supply` regulator resolves the missing-regulator message, and Kodi renders through Panfrost/Mali-T820 via Mesa with no scheduler timeouts, page faults, or fatal init errors under sustained playback. The recurring `shader/tiler/l2 power transition timeout` log lines are a known-cosmetic Amlogic issue and are not addressable from this board's DT. See `experiments/007-gpu-confirmed.md`.
- Known non-blocking issue: `meson-vdec`/`videobuf2` leaves decoder buffers active on stream stop/seek (`Couldn't find ref. frame`, `__vb2_queue_cancel` warning). Decoder-path bug, unrelated to GPU; tracked in `docs/ROADMAP.md`.

## Current prototype warning

The first v0.2 overlay draft is **superseded**. It had a DTS overlay-root syntax error and incorrect hard-coded Meson GXL GPIO offsets. Use the corrected file after pulling the latest repository commit.

## Troubleshooting

### Bluetooth: pairing/connecting hangs, then adapter disappears until reboot

**Symptom:** connecting a Bluetooth device (e.g. speakers) from the LibreELEC UI hangs forever; afterwards `bluetoothctl list` shows nothing ("No default controller available") and only a reboot brings Bluetooth back.

**Cause (upstream LibreELEC bug, present in the stock image — verified in `/usr/lib/udev/rules.d/98-mactool.rules` inside the untouched SYSTEM squashfs):** LE's `98-mactool.rules` uses `KERNEL=="hci[0-9]*"`, whose trailing `*` also matches HCI *connection* devices (`hci0:1`, `hci0:2`, …) that appear for **every** Bluetooth connection. Each connection therefore spawns `mactool-bt@hci0:N.service`, and `mactool-config` runs `btmgmt --index 0:N public-addr …`, which btmgmt parses as index `0`: a `public-addr` write on the **live, connected** QCA9377 forces a chip firmware reset, the UART re-init fails (`Bluetooth: hci0: Opcode 0x0c03 failed: -110`) and the controller wedges until reboot. The boot-time run against the real adapter (`mactool-bt@hci0`) is legitimate and must be kept — it sets the stable per-device BT address.

**Fix (deployed on this box 2026-12-03):** udev gives a same-named file in `/storage/.config/udev.rules.d/` priority over the system one (`/etc/udev/rules.d` symlinks there), so drop in an override matching **only real adapters** (no trailing `*`):

```sh
ssh root@<box> 'cat > /storage/.config/udev.rules.d/98-mactool.rules <<EOF
SUBSYSTEM=="bluetooth", KERNEL=="hci[0-9]", ACTION=="add", TAG+="systemd", ENV{SYSTEMD_WANTS}+="mactool-bt@%k.service"
EOF
udevadm control --reload'
```

Then reboot once (the adapter is already wedged if you hit the bug). Verified: only the legitimate boot-time `mactool-bt@hci0` runs, no `mactool-bt@hci0:N` spawns, pairing/connecting from the UI works. Note: the first connect after boot can be slow (the chip ignores `public-addr` until firmware patching finishes, so the boot-time mactool retries for up to 45 s) — cosmetic, not the bug. This fix is **not** yet shipped in the CI images; re-apply it after a fresh flash.

## Safety / experiment discipline

1. **Do not write to internal eMMC during initial work.**
2. Keep the known-good LibreELEC SD card as a recovery baseline.
3. Make one DT change per experiment where practical.
4. Record image version, DTB, source commit, boot result and logs.
5. Do not publish real device MAC addresses, Wi-Fi BSSIDs or serial numbers.

## Reproduce from scratch

On a Linux development host:

```bash
git clone <this-repository>
cd magicsee-iron-linux-lab
./scripts/check-tools.sh
./scripts/fetch-upstreams.sh
./scripts/fetch-libreelec.sh
```

Then use the official LibreELEC AMLGX `box` image for SD-card boot and select the DTB through `uEnv.ini`.

For source-only DT experiments:

```bash
./scripts/compile-dtb.sh patches/iron-plus-bt-only.dts
```

The compiler does **not** require a full kernel `defconfig`; it uses the Linux DTS source/includes directly. This avoids the sparse-checkout/Kconfig problem encountered during the first attempt.

## Flash-and-boot CI images

A weekly GitHub Actions workflow (`.github/workflows/build-image.yml`, Mondays 06:00 UTC, plus manual dispatch with a `force` option) builds a ready-to-flash LibreELEC image for the IRON+ and publishes it as a [Release](../../releases) tagged `le-<LE-tag>-build<n>` (marked pre-release). The workflow detects the newest LibreELEC release tag automatically and rebuilds only when that tag — or the board DTS, the pinned Linux commit, the remote keymaps or the CI scripts — changes. Each image is the official LibreELEC box image for the detected tag with the v1.0 board DTB, `uEnv.ini` DTB selection, the IR remote config and the cosmetic `display.service` mask preinstalled: write it to a microSD card and boot. Each release also carries the standalone device tree (`meson-gxm-magicsee-iron-plus.dtb` + sha256 and its `iron-plus.dts` source) for use with other distros (Armbian, mainline). **SD-card only, as always — never write these images to the internal eMMC.**

**These images are untested until hardware-verified on a real box — flash at your own risk.** The `manifest.json` asset records the exact build inputs (LibreELEC tag, image/DTB sha256, pinned Linux commit, state key, build date).

Because these images ARE LibreELEC, upgrades between versions use the standard LibreELEC update procedure: drop the new image/tar into `/storage/.update` and reboot, or use LibreELEC Settings → Updates. User data in `/storage` (remote config, user-installed `board-2.bin`) survives upgrades.

The images ship **without** `board-2.bin` (vendor firmware that cannot be redistributed in a public repo); Wi-Fi works out of the box via the generic `board.bin` fallback. See [docs/WIFI-BOARD2.md](docs/WIFI-BOARD2.md) for why it is not included and how to add it yourself after flashing.

## Front-panel LEDs

The board DT exposes the two front-panel LEDs (decoded from the stock Android DTB, experiment 018) and CI images ship a small helper (`iron-led-status.timer`, every 5 s) that turns them into a network status indicator:

| Panel color | Meaning |
|---|---|
| off | board off |
| blue | booting / connecting to the network |
| violet (blue + red) | connected (`connman` state `online`) |
| red | on, but no network connection |

The LEDs are standard kernel LED class devices (`/sys/class/leds/iron-plus:blue:power`, `...:red:aux`), so they can also be driven manually or re-purposed. Sources in `artifacts/led-status/`; decoding + validation details in `experiments/018-front-panel-leds.md`.

## Stock eMMC backup

With the box booted from SD and reachable over SSH, a read-only full backup of the internal eMMC (boot partitions + full user area, with checksums and metadata) is:

```bash
./scripts/backup-emmc.sh          # defaults root@10.20.1.204, see docs/BACKUP.md
```

Nothing is written to the eMMC. Details in `docs/BACKUP.md`.

## Experiment status

1. `001-modern-q201-baseline` — DONE.
2. BT-only / Ethernet-only standalone DTs (002/003) — never booted standalone;
   superseded by the combined v0.2.2 overlay, kept as regression-isolation material.
3. v0.2.2 combined overlay — hardware-verified: Ethernet, Bluetooth, Wi-Fi (008), GPU (007).
4. v1.0 stable standalone board DTS (`patches/iron-plus.dts`) — built, proven
   semantically equivalent to the v0.2.2 overlay result, and hardware-verified
   2026-12-02 (009). Canonical artifact; overlay pipeline kept intact.
5. QCA9377 board-data/calibration (`board-2.bin` warning) — **investigated** (010):
   no SDIO entry exists in upstream `board-2.bin` at all; generic `board.bin`
   fallback in use. Only remaining option is extracting real module data from
   stock Android firmware (Phase 6 dependency).
6. Only much later: eMMC installation, if desired and recoverable.

## Important distinction

The legacy exact IRON+ tree and modern Q201 differ materially. The legacy tree uses an **external RGMII PHY** and board-specific reset/pin information; modern `meson-gxm-q201.dts` describes an **internal RMII PHY**. Therefore a custom modern IRON+ DT is expected to be necessary for Gigabit Ethernet.

## One-command prototype deployment

Once the official LibreELEC 12.2.1 image is written to the SD card and its BOOT partition is mounted, the full v0.2 prototype can be built and staged with:

```bash
./scripts/build-and-stage-prototype-v0.2.sh /run/media/$USER/LIBREELEC
sync
```

This performs only file-level work on the mounted SD BOOT partition. It uses the already-proven `meson-gxm-q201.dtb` from that card as its base, creates a normal merged DTB with `fdtoverlay`, backs up `uEnv.ini`, and selects the prototype. It never writes a raw disk image and never addresses the eMMC.

To verify the final DTB before boot:

```bash
./scripts/verify-prototype-v0.2.sh
```
