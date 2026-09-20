#!/usr/bin/env bash
set -euo pipefail
OUT="${1:-/storage/iron-plus-report}"
mkdir -p "$OUT"
{
  echo '=== date ==='; date -Is
  echo '=== uname ==='; uname -a
  echo '=== os-release ==='; cat /etc/os-release
  echo '=== cmdline ==='; cat /proc/cmdline
  echo '=== model ==='; cat /proc/device-tree/model 2>/dev/null || true
  echo '=== compatible ==='; tr '\0' '\n' < /proc/device-tree/compatible 2>/dev/null || true
  echo '=== memory ==='; free -h; grep -E 'MemTotal|MemAvailable|CmaTotal|CmaFree' /proc/meminfo || true
  echo '=== block ==='; lsblk -o NAME,SIZE,TYPE,FSTYPE,LABEL,MOUNTPOINTS 2>/dev/null || true
  echo '=== network ==='; ip -br link; ip -br addr
  echo '=== firmware paths ==='; find /lib/firmware/ath10k/QCA9377 -maxdepth 2 \
      \( -type f -o -type l \) -print 2>/dev/null || true
} > "$OUT/system.txt"
lsmod > "$OUT/modules.txt" 2>&1 || true
dmesg > "$OUT/dmesg.txt"
dmesg | grep -Ei 'meson|amlogic|dwmac|stmmac|ethernet|phy|mdio|rgmii|rmii|wifi|wlan|sdio|ath10k|qca9377|bluetooth|hci|uart|gpio|hdmi|drm|panfrost|mali|mmc|emmc' > "$OUT/dmesg-relevant.txt" || true
ethtool eth0 > "$OUT/ethtool-eth0.txt" 2>&1 || true
rfkill list > "$OUT/rfkill.txt" 2>&1 || true
bluetoothctl show > "$OUT/bluetoothctl.txt" 2>&1 || true
cat /sys/bus/sdio/devices/mmc2:0001:1/modalias > "$OUT/sdio-modalias.txt" 2>/dev/null || true
cat /proc/device-tree/model > "$OUT/dt-model.txt" 2>/dev/null || true
if command -v dtc >/dev/null 2>&1; then dtc -I fs -O dts -o "$OUT/live.dts" /proc/device-tree; fi
printf 'Report captured at %s\n' "$OUT"
