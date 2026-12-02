# Experiment 011 — HEVC 10-bit hardware decode hangs the SoC

Date: 2026-12-02

## Trigger

User report: some videos do not start and eventually freeze the whole
system — not just the Kodi UI, SSH dies too; hard reboot required.
Sample file: `Another.Simple.Favor.2025.1080p.WEB-DL.DDP5.1.x265` —
**HEVC Main 10@L4.1, 1920×960, 24 fps, ~1.7 Mbps**.

## Findings

1. The hang is in `meson-vdec`'s HEVC decode path, not the GPU (Panfrost)
   and not missing firmware: LibreELEC 12.2.1 ships Amlogic's own
   `gxl_hevc.bin` + `gxl_hevc_mmu.bin` and they load fine.
2. The stock Android 7.1.2 system (read-only mounted from the eMMC backup,
   `/system` at offset 876 MiB) contains **no separate vdec firmware** —
   in the vendor stack it is compiled into the kernel driver. Nothing
   extractable that would help mainline.
3. **Known upstream limitation**: meson-vdec HEVC on GXL/GXM hard-crashes
   on 10-bit output (multiple upstream reports: "10-bit doesn't work",
   "10-bit output results in hard crashes"). A firmware source-restart
   livelock in the decoder wedges the SoC — consistent with losing SSH.
4. **Confirmation test (user, hardware)**: Kodi "Allow hardware
   acceleration" OFF → the same file plays (software decode), with heavy
   stuttering (4×Cortex-A53 is too slow for HEVC Main10 1080p). HW accel
   ON → hang. Hypothesis confirmed.
5. **Bonus finding (user, hardware)**: with HW accel OFF, **seeking works
   perfectly too** — no green frames, no black frames. This proves the
   seek corruption (symptom 1) is also entirely a `meson-vdec` hardware
   decode problem (the STREAMON/STREAMOFF race only exists in the HW path);
   the software decode path is clean.

## Related but separate

- Seek corruption (green/black frames) on 8-bit H.264/HEVC = the known
  meson-vdec STREAMON/STREAMOFF session race (dmesg `__vb2_queue_cancel`
  splat observed at t=616 s on this boot) — tracked in ROADMAP known
  issues.
- In-flight upstream series `[PATCH v7 00/19] media: meson: vdec: Fix
  lifecycles, race conditions, and stability bugs` (dri-devel, 2026-07)
  targets these hangs/races; an earlier version was reported to regress
  seeking into a full hang — do not backport blindly, track final merge.

## Conclusions / options

- **Every observed playback problem (seek corruption AND 10-bit hangs) is
  confined to the hardware decoder (`meson-vdec`).** With HW accel off,
  playback and seeking are both flawless — the only cost is CPU (stutter
  on 10-bit HEVC 1080p; fine for lighter content).
- 10-bit HEVC HW decode is unusable on GXM mainline today; not fixable
  from DT or firmware. Options (decision pending with user):
  a. Keep HW accel on; avoid/re-encode/transcode 10-bit HEVC files.
  b. Test a newer LibreELEC AMLGX nightly/newer kernel on a spare SD to
     see whether the vdec lifecycle series improves the situation.
  c. Long-term: custom kernel with the merged vdec fix series.
- No eMMC/Android-derived fix exists for this class of problem.
