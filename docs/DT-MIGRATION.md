# DT migration notes

## Ethernet

Historical exact-board evidence:

```text
external PHY
RGMII
GPIOZ_14 PHY reset
GPIOZ_4 / GPIOZ_5 Ethernet-related pins
mc_val = 0x1621
cali_val = 0x20000
internal_phy = 0
```

Modern baseline evidence:

```text
internal GXL PHY
RMII
PHYAD 8
10/100 only
```

Upstream GXM Q200 demonstrates a modern external-MDIO/RGMII topology. Our first Ethernet candidate intentionally uses that generic upstream mechanism plus the evidence-backed IRON+ GPIOZ_14 reset, without yet carrying legacy vendor-only tuning values.

## Bluetooth

Live baseline:

```text
uart_A / serial@84c0 disabled
only ttyAML0 debug UART exposed
```

Evidence-backed candidate:

```dts
&uart_A {
    status = "okay";
    pinctrl-0 = <&uart_a_pins>, <&uart_a_cts_rts_pins>;
    pinctrl-names = "default";
    uart-has-rtscts;

    bluetooth {
        compatible = "qcom,qca9377-bt";
        enable-gpios = <&gpio GPIOX_17 GPIO_ACTIVE_HIGH>;
        max-speed = <2000000>;
        clocks = <&wifi32k>;
        clock-names = "lpo";
    };
};
```

This is an experimental translation into modern bindings, not yet verified on the physical board.

## Combined v0.1 decisions

The combined prototype changes the Wi-Fi power-sequence GPIO from the generic Q201 `GPIOX_17` to the historical Q201/IRON+ `GPIOX_6`, because `GPIOX_17` is simultaneously needed as the Bluetooth enable/reset line. This is the main new risk introduced by combining the subsystems.

The GPU change is intentionally a software-modelled 950 mV fixed regulator. Mainline GXM already supplies the OPP table and Panfrost compatible. Current field reports show that a dummy/fixed regulator can remove the missing-regulator error but does not necessarily cure the three power-transition timeout classes, so functional GPU acceleration must be verified separately.
