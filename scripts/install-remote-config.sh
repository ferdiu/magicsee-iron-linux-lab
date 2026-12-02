#!/usr/bin/env bash
# Install the Magicsee IRON+ IR remote configuration onto a mounted
# LibreELEC STORAGE partition (fresh installs / other cards).
#
# Usage: ./scripts/install-remote-config.sh /run/media/$USER/STORAGE
#
# What it installs (see experiments/015-remote-keymap.md):
#   <storage>/.config/rc_maps.cfg                          -> maps meson-ir to our keytable
#   <storage>/.config/rc_keymaps/magicsee-iron-plus.toml   -> NEC scancode -> keycode table
#   <storage>/.kodi/userdata/keymaps/keyboard.xml          -> Kodi bindings for buttons whose
#                                                             extended evdev keycodes Kodi drops
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"

if [ $# -ne 1 ]; then
  echo "usage: $0 /path/to/mounted/LIBREELEC-STORAGE" >&2
  exit 2
fi
STORAGE="$1"
[ -d "$STORAGE" ] || { echo "ERROR: not a directory: $STORAGE" >&2; exit 1; }

KEYTABLE_SRC="$ROOT/artifacts/rc_keymaps/magicsee-iron-plus.toml"
KODIKEYMAP_SRC="$ROOT/artifacts/rc_keymaps/keyboard.xml"
[ -f "$KEYTABLE_SRC" ] || { echo "ERROR: missing $KEYTABLE_SRC" >&2; exit 1; }
[ -f "$KODIKEYMAP_SRC" ] || { echo "ERROR: missing $KODIKEYMAP_SRC" >&2; exit 1; }

install -d "$STORAGE/.config/rc_keymaps" "$STORAGE/.kodi/userdata/keymaps"
install -m 0644 "$KEYTABLE_SRC" "$STORAGE/.config/rc_keymaps/magicsee-iron-plus.toml"
install -m 0644 "$KODIKEYMAP_SRC" "$STORAGE/.kodi/userdata/keymaps/keyboard.xml"
printf 'meson-ir rc-empty magicsee-iron-plus.toml\n' > "$STORAGE/.config/rc_maps.cfg"

echo "Installed remote configuration to $STORAGE"
echo "The udev rule (70-infrared.rules) picks up .config/rc_maps.cfg at boot."
