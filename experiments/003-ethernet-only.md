# Experiment 003 — Ethernet-only candidate

Status: READY TO COMPILE / NOT YET BOOT-TESTED

Candidate: `patches/iron-plus-ethernet-only.dts`

Hypothesis: the physical IRON+ Gigabit port is attached to an external RGMII PHY; the generic Q201 DT incorrectly selects the Q201 reference-board internal RMII PHY.

Procedure:

```bash
./scripts/fetch-upstreams.sh
./scripts/compile-dtb.sh patches/iron-plus-ethernet-only.dts
./scripts/verify-dtb.sh artifacts/dtb/iron-plus-ethernet-only.dtb
```

After boot:

```bash
ip link set eth0 up
ethtool eth0
ethtool eth0 | grep -E '1000|Link detected|Transceiver|PHYAD'
dmesg | grep -Ei 'dwmac|eth|phy|mdio|rgmii|rmii'
```
