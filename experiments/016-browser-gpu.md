# Experiment 016 — Browser GPU acceleration on the IRON+ (unrelated / performance note)

Date: 2026-12-02 — LibreELEC-Amlogic.aarch64-13.0-nightly-20261113-23b6180
(kernel 7.3.4), v1.0 board DTB, Panfrost/Mali-T820.

Unrelated to the board bring-up (performance/curiosity note): can the box
run desktop browsers via the community `tools.flatpak` Kodi addon with
GPU acceleration? Both Mozilla Firefox and Chromium were tested. Apps run
inside a nested labwc Wayland session (`tools.externalhelper`) on
Panfrost.

## Firefox (org.mozilla.firefox)

- Default (GPU path): **blank/black rendering areas** (artifacts).
- Fix: force software WebRender via profile override
  `user.js` → `user_pref("gfx.webrender.software", true);` in
  `/storage/.var/app/org.mozilla.firefox/config/mozilla/firefox/<profile>/`.
- Result: artifact-free, usable, but slow (4×A53 software rasterization).

## Chromium (org.chromium.Chromium)

Goal: determine whether it runs with hardware acceleration.

Evidence and findings:

- Launch flags are NOT read from `chromium-flags.conf` (the flatpak
  wrapper just `exec cobalt "$@"`); they must be injected into the
  launcher addon `flatpak.chromium/default.py` args. (Launcher reverted
  to stock afterwards.)
- With `--ignore-gpu-blocklist --enable-gpu`, both `--use-gl=egl` and
  `--use-angle=gles-egl` DO load Panfrost (render node
  `/dev/dri/renderD128` = `d00c0000.gpu`), but the GPU immediately faults
  with kernel `js fault, status=INSTR_INVALID_ENC` and Chromium
  self-disables GL (`use-gl=disabled` in the GPU process cmdline).
- Without those flags (stock), EGL initialization fails outright (GPU
  process loads EGL/GBM but no DRI driver), also ending in CPU
  compositing.
- Net result: **Chromium runs with zero hardware acceleration on this
  SoC** (Skia CPU compositing) — laggy, same as software Firefox.
- The flatpak Mesa runtime does ship `panfrost_dri.so`, so the blocker is
  the Mali-T820/Panfrost shader-fault issue, not packaging.

## Conclusion

Hardware-accelerated desktop browsing is **not viable** on this board
today: Chromium's GL/GLES shader workload faults the Mali-T820 under
Panfrost; Firefox's GPU path shows artifacts in the nested session. Both
browsers effectively run software rendering — usable but slow. This is a
hardware/driver ceiling (2016 TV-box SoC), not a configuration issue; a
future Panfrost/Mesa fix for the T820 instruction faults would let a
browser update pick up HW accel automatically. The IRON+ remains an
excellent media center, marginal desktop.

Related: `experiments/015-remote-keymap.md` (remote config; separate).
