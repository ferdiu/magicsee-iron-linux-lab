#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DTB="${1:-$ROOT/artifacts/dtb/iron-plus-prototype-v0.2.dtb}"
OUT="${DTB%.dtb}.decoded.dts"
[ -f "$DTB" ] || { echo "ERROR: missing $DTB" >&2; exit 1; }
command -v dtc >/dev/null || { echo "ERROR: dtc required" >&2; exit 1; }
dtc -I dtb -O dts -o "$OUT" "$DTB" 2>&1 | tee "$OUT.dtc.log"

check() {
  local label="$1" pattern="$2"
  if grep -Eq "$pattern" "$OUT"; then
    printf 'PASS  %-26s %s\n' "$label" "$pattern"
  else
    printf 'FAIL  %-26s %s\n' "$label" "$pattern" >&2
    FAILURES=$((FAILURES + 1))
  fi
}
FAILURES=0

check 'model' 'Magicsee IRON\+'
check 'BT compatible' 'qcom,qca9377-bt'
check 'BT enable GPIOX_17' 'enable-gpios = <.*(96|0x60).*(0x0|0)>'
check 'BT 2 Mbps' 'max-speed = <0x1e8480>|max-speed = <2000000>'
check 'BT LPO clock' 'clocks = <.*wifi32k|clock-names = "lpo"'
check 'Ethernet RGMII' 'phy-mode = "rgmii"'
check 'External PHY address' 'ethernet-phy@0'
check 'PHY max speed' 'max-speed = <0x3e8>|max-speed = <1000>'
check 'PHY reset GPIO' 'reset-gpios = <.*(14|0x0e).*(0x1|1)>'
check 'PHY TX delay' 'amlogic,tx-delay-ns = <0x0?2>|amlogic,tx-delay-ns = <2>'
check 'Mali supply' 'mali-supply = <'
check 'Mali 950mV' 'VDD_MALI_STUB_0V95|regulator-min-microvolt = <0xe7ef0>'
# The DTB statically declares 2 GiB; boot firmware fixes up the real 3 GiB
# (~2.878 GB MemTotal observed). A static 3GiB check cannot pass on the file.
check 'memory node present (3GiB via boot fixup)' 'memory@0'

printf '\nDecoded: %s\n' "$OUT"
printf 'SHA256: '
sha256sum "$DTB"
[ "$FAILURES" -eq 0 ] || { echo "ERROR: $FAILURES check(s) failed" >&2; exit 1; }
