# Experiment 015 — IR remote not working on LibreELEC (root cause + full keymap)

Date: 2026-12-02 — LibreELEC-Amlogic.aarch64-13.0-nightly-20261113-23b6180
(kernel 7.3.4), v1.0 board DTB.

## Symptom

After the LE 13 flash (experiment 012), the Magicsee IRON+ IR remote did
nothing in Kodi. (The USB mini keyboard worked.)

## Root-cause chain (systematic debugging, evidence at each step)

1. **Hardware/driver fine:** `meson-ir` registered as rc0/input4/lirc0,
   and raw NEC scancodes were received on every button press
   (`ir-keytable -t`). Not a DT or driver issue.
2. **No keytable loaded:** loaded keymap was `rc-empty`. The default
   `/etc/rc_maps.cfg` maps `meson-ir rc-empty libreelec_multi.toml`, and
   loading it manually worked — but `libreelec_multi.toml` targets
   MCE-style remotes, not this NEC remote, so buttons still did nothing.
3. **Scancode identification:** the remote is the Magicsee N5-style NEC
   remote (same code family as the X96 Max map). All codes captured on
   hardware (table below).
4. **Back "not working" was actually working:** with Kodi debug logging,
   `HandleKey: escape pressed, window 10000, action is PreviousMenu` —
   the keypress reached Kodi but on the **Home window** `PreviousMenu` is
   a no-op, so it looked dead. Same for `KEY_HOME` (maps to `FirstPage`,
   not "go to Home window").
5. **Extended keycodes are silently dropped by Kodi:** `KEY_HOMEPAGE`,
   `KEY_INFO`, `KEY_RED`, `KEY_AUDIO`, `KEY_GREEN`, `KEY_FAVORITES`,
   `KEY_LANGUAGE` produced **no libinput event at all** in Kodi's debug
   log, while basic keys (Escape, arrows, numbers, volume, `KEY_MUTE` =
   XF86AudioMute, `KEY_POWER` = XF86PowerOff, `KEY_CONTEXT_MENU`,
   backspace) translate fine. Fix: map those buttons to plain letter
   keys (always handled) and bind the letters to Kodi actions via
   `/storage/.kodi/userdata/keymaps/keyboard.xml`.
6. Debugging note: after a Kodi restart, Kodi grabs `/dev/input/event4`
   exclusively — `ir-keytable -t`/evdev dumps then see nothing. Stop
   Kodi first when capturing (`systemctl stop kodi`).

## Scancode table (NEC, captured on hardware)

| Button | scancode | Assigned keycode | Kodi action |
|---|---|---|---|
| Power (big red) | 0x140 | KEY_POWER | Shutdown menu |
| Volume up | 0x118 | KEY_VOLUMEUP | VolumeUp |
| Volume down | 0x110 | KEY_VOLUMEDOWN | VolumeDown |
| Mute (dedicated) | 0x141 | KEY_MUTE | Mute |
| Cursor/icon | 0x100 | KEY_I | Info overlay |
| Red "app" | 0x143 | KEY_A | ActivateWindow(AddonBrowser) |
| Back | 0x119 | KEY_ESC | PreviousMenu |
| Arrows | 0x116/0x151/0x150/0x11a | KEY_UP/LEFT/RIGHT/DOWN | navigation |
| OK | 0x113 | KEY_OK | Select |
| Home | 0x111 | KEY_H | ActivateWindow(Home) |
| Context menu | 0x14c | KEY_CONTEXT_MENU | ContextMenu |
| Menu | 0x147 | KEY_MENU | Menu |
| Previous/Play-pause/Next | 0x159/0x15a/0x158 | KEY_PREVIOUS/PLAYPAUSE/NEXT | transport |
| Delete-char | 0x142 | KEY_BACKSPACE | Backspace |
| Digits 0–9 | 0x101,0x14e,0x10d,0x10c,0x14a,0x109,0x108,0x146,0x105,0x104 | KEY_NUMERIC_* | numbers |
| Green music | 0x10f | KEY_M | ActivateWindow(Music) |
| Yellow movie | 0x156 | KEY_V | ActivateWindow(Videos) |
| Blue favorites | 0x157 | KEY_F | ActivateWindow(FavouritesBrowser) |
| World | 0x106 | KEY_L | AudioNextLanguage |

## Files

- `artifacts/rc_keymaps/magicsee-iron-plus.toml` — NEC scancode → keycode
  table (33 entries).
- `artifacts/rc_keymaps/keyboard.xml` — custom Kodi global keymap binding
  the letter keys for buttons whose extended keycodes Kodi drops.
- Install on the box: `/storage/.config/rc_maps.cfg` +
  `/storage/.config/rc_keymaps/` + `/storage/.kodi/userdata/keymaps/`.
- Fresh installs: `scripts/install-remote-config.sh /path/to/STORAGE`
  (the udev rule `70-infrared.rules` prefers `.config/rc_maps.cfg` when
  present, so it persists across reboots).

## Verification

User-verified on hardware: every button works, including Home
(Home window), mute, cursor-icon (Info), red app (Add-ons browser),
green/yellow/blue shortcuts, world (audio language), back, context menu,
power, arrows, OK, volume, digits, delete-char, transport keys.

## Notes

- No MACs/BSSIDs/serials recorded. SD-only change; eMMC untouched.
- Unrelated side experiment: Firefox via the `tools.flatpak` addon
  renders artifact-free only with `gfx.webrender.software=true`
  (software WebRender — the GPU path shows blank/black areas under the
  nested labwc Wayland session on Panfrost); slow on 4×A53 as expected.
  Profile override written to the flatpak Firefox profile's `user.js`.
- Chromium (flatpak) GPU acceleration was investigated the same day and
  is **not viable** on Mali-T820: with `--ignore-gpu-blocklist
  --enable-gpu`, both `--use-gl=egl` and `--use-angle=gles-egl` load
  Panfrost but hit kernel `js fault, status=INSTR_INVALID_ENC` faults, so
  Chromium self-disables GL (`use-gl=disabled`) and falls back to CPU
  compositing. Reverted to stock launch args; both browsers effectively
  run software rendering (usable, slow).
