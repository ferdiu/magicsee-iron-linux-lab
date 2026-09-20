# Baseline information collection commands

These are the commands actually used/derived during the first real-device capture. They are kept here so the experiment can be repeated and compared.

```sh
mkdir -p /storage/iron-plus-report
cat /flash/uEnv.ini
cat /proc/cmdline
cat /proc/device-tree/model
tr '\0' '\n' < /proc/device-tree/compatible
uname -a
cat /etc/os-release
free -h
grep -E 'MemTotal|MemAvailable|CmaTotal|CmaFree' /proc/meminfo
lsblk -o NAME,SIZE,TYPE,FSTYPE,LABEL,MOUNTPOINTS
ip -br link
ip -br addr
lsmod
find /lib/firmware/ath10k/QCA9377 -maxdepth 2 -ls
find /lib/firmware/qca -maxdepth 1 -ls
dmesg | grep -Ei 'meson|amlogic|dwmac|stmmac|ethernet|phy|mdio|rgmii|rmii|wifi|wlan|sdio|ath10k|qca9377|bluetooth|hci|uart|gpio|hdmi|drm|panfrost|mali|mmc|emmc'
rfkill list
bluetoothctl show
ethtool eth0
ls -l /sys/class/net
find /sys/bus/sdio/devices -maxdepth 2 -print -exec sh -c 'cat "$1/modalias" 2>/dev/null' _ {} \;
dtc -I fs -O dts -o /storage/iron-plus-report/live.dts /proc/device-tree
```

The first capture also used a larger shell script; see `scripts/capture-iron-plus.sh`.
