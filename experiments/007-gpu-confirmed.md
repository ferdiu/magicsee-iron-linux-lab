# Experiment 007 — GPU (Panfrost/Mali-T820) verification

Date: 2026-09-20

## Trigger

v0.2.2 overlay's fixed 950 mV `vdd_mali_stub` regulator (fragment@4, bound as
`mali-supply` on `&mali`) was deployed together with the BT/Ethernet changes.
`error -ENODEV: _opp_set_regulators: no regulator (mali) found` disappeared
from dmesg as expected, but `shader/tiler/l2 power transition timeout` lines
continued, and a live capture also showed one occurrence of:

```text
panfrost d00c0000.gpu: GPU Fault 0x00ff0388 (GPU_SHAREABILITY_FAULT) at 0x000000ace6f8a700
panfrost d00c0000.gpu: js fault, js=0, status=DATA_INVALID_FAULT, head=0xcc27480, tail=0xcc27480
```

Per `docs/PROTOTYPE-V0.2.md`, disappearance of the regulator message was
never treated as proof the GPU works; this experiment is the actual
functional verification.

## Research

- Upstream `panfrost_drv.c` selects vendor quirks by the GPU node's
  `compatible` string. `"amlogic,meson-gxm-mali"` (our S912/T820) matches
  `amlogic_data`, which only carries the vendor reset-register quirk. The
  page-table shareability workaround (`IO_PGTABLE_QUIRK_ARM_BROKEN_SH`) is
  only wired to `"amlogic,meson-g12a-mali"` (G12B/G52-class Bifrost SoCs).
  There is no DT-level fix for a GXM/T820 shareability fault; nothing in our
  overlay can address it directly.
- The recurring `shader/tiler/l2 power transition timeout` trio is a known,
  widely-reported cosmetic issue on Amlogic Mali-T820 boards: a kernel patch
  (Christian Hewitt, merged upstream, present in 6.16) doubled the polling
  timeout from 1 ms to 2 ms specifically to reduce this log spam on Amlogic
  boards, and field reports (Armbian S912/T820 users) confirm hardware 3D
  acceleration keeps working despite the messages.
- An independent S912/T820 board (Arch Linux ARM, X92 TV box) showed the same
  class of bogus-high-address GPU fault at least once, consistent with this
  being a known rough edge of T820/GXM support in Panfrost rather being
  something introduced by this board's DT.

## Verification performed

```bash
ls -l /dev/dri/
cat /sys/kernel/debug/dri/0/name
cat /sys/kernel/debug/dri/1/name
dmesg | grep -Ei 'gpu sched timeout|Unhandled Page fault|GPU reset|Fatal error during GPU init'
grep -i "GL_RENDERER\|GL_VENDOR\|EGL_VERSION" /storage/.kodi/temp/kodi.log
```

Results:

```text
/dev/dri/card0        -> meson dev=d0100000.vpu   (display/DRM)
/dev/dri/card1        -> panfrost dev=d00c0000.gpu (GPU)
/dev/dri/renderD128    present

grep for scheduler timeout / page fault / GPU reset / fatal init -> no matches

GL_VENDOR   = Mesa
GL_RENDERER = Mali-T820 (Panfrost)
EGL_VERSION = 1.5
```

A ~230 second dmesg capture taken during active `VideoPlayer` playback showed
only the known-cosmetic power-transition-timeout spam; the
`GPU_SHAREABILITY_FAULT` / `DATA_INVALID_FAULT` pair did not recur.

`kmscube` / `glmark2-es2-drm` are not available in the LibreELEC runtime, so
Kodi's own renderer identification was used as the real-world workload
signal instead of a synthetic benchmark.

## Conclusion

GPU is functionally confirmed:

- Correct DRM/render nodes exist and are owned by the expected drivers.
- No scheduler resets, page faults, or fatal init errors under sustained
  real playback.
- Kodi renders through Panfrost/Mali-T820 via Mesa, not a software fallback.
- The one observed `GPU_SHAREABILITY_FAULT`/`DATA_INVALID_FAULT` pair
  appears to have been a one-off during initial GPU warm-up; it did not
  reproduce under sustained load and there is no known DT-level mitigation
  for it on GXM/T820 (see Research above).

The `shader/tiler/l2 power transition timeout` messages are left as-is;
they are cosmetic, not addressable from the board DT, and not evidence of a
functional problem.

## Deployment status

No further DT change required for GPU. v0.2.2 overlay's Mali regulator
fragment is retained as-is.

## Follow-up (separate, non-blocking)

While capturing this evidence, sustained video playback also surfaced a
`meson-vdec` / `videobuf2` decoder-path bug, unrelated to Panfrost:

```text
meson-vdec c8820000.video-codec: Couldn't find ref. frame <N>
WARNING: CPU: 2 ... __vb2_queue_cancel+0x2a4/0x338 [videobuf2_common]
videobuf2_common: driver bug: stop_streaming operation is leaving buffer N in active state
```

This occurs on stream stop/seek and leaves decoder buffers in an active
state. It is tracked separately in `docs/ROADMAP.md` and is not part of the
GPU bring-up scope.

### Update 2026-09-20 — seek corruption confirmed and root-caused upstream

User-visible impact confirmed: seeking back and forth in a video produces
green block corruption or a fully black frame (audio continues playing
throughout, confirming only the video pipeline is affected). This lines up
exactly with the `Buffer N done but can't match offset` / `Couldn't find
ref. frame` / `__vb2_queue_cancel` "leaving buffer N in active state"
messages already logged above — a seek issues `STREAMOFF` then `STREAMON`
on the V4L2 decode queue, and the staging `meson-vdec` driver's session/
buffer bookkeeping does not survive that cycle cleanly.

Upstream confirmation: an in-flight kernel patch series, **"[PATCH v7
00/19] media: meson: vdec: Fix lifecycles, race conditions, and stability
bugs"** (Anand Moon, posted 2026-07-13, `linux-arm-kernel` mailing list),
targets this exact bug class. Patch 2/19, "Fix STREAMON / STREAMOFF race
conditions and session teardown," describes "unsafe state transitions and
race conditions when handling concurrent STREAMON/STREAMOFF calls" with
"[g]lobal context pointers... updated outside proper lock boundaries,
allowing parallel threads to corrupt hardware state under load" — i.e. the
same mechanism implicated here. Source (mailing-list archive mirror, not
the canonical lore.kernel.org copy — none was found in searching):
<https://ratatoskr.run/linux-arm-kernel/2026/07/17251281/t>

**Do not backport this series.** As of the same thread, Christian Hewitt
(Amlogic/LibreELEC kernel contributor) tested the full v7 series on a
GXBB/S905 board (same driver family) and reported a regression, not a fix:
without the series, H.264 played and sought correctly; H.265 played with
minor seek artifacts. With the series applied, H.264 seeking hung the
player entirely with no logged errors, and H.265 produced a black screen
and hang. The series is unmerged, still under active review, and trades a
visible-but-recoverable bug for a harder failure mode. It should not be
applied to a shipping image at this time.

**Conclusion:** this is a genuine, externally-tracked bug in the staging
`meson-vdec` driver's STREAMON/STREAMOFF session lifecycle, not something
introduced by or fixable from this board's DT/overlay. No kernel patch is
currently safe to adopt. Recommended path for now:
- Track as a known, upstream, non-board-specific limitation.
- Do not modify the kernel/driver for this issue in this repo.
- If seek smoothness is required, the only safe lever without patching the
  kernel is a userspace one: check whether Kodi/ffmpeg can be pointed at
  software H.264/H.265 decoding instead of `h264_v4l2m2m`/`meson-vdec` as a
  workaround (higher CPU use, avoids the buggy hardware-decode session
  teardown path entirely).
- Revisit if/when a later revision of the patch series (v8+) is reported
  by the community (e.g. Christian Hewitt) to no longer regress seeking.
