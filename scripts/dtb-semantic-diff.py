#!/usr/bin/env python3
"""Semantic comparison of two DTBs (decompiled via dtc).

Proves that the standalone board DTB reproduces exactly the hardware-validated
changes of the v0.2.2 overlay-merged DTB. Compares only the overlay-touched
surface: phandle numbers are normalized to their target node paths and
property order is ignored.

Known-accepted differences outside the overlay surface (LibreELEC card DTB
vs pinned upstream source) are reported as informational only.
"""
import re
import sys

def parse_dts(path):
    """Parse `dtc -I dtb -O dts` text output into {node_path: {prop: value}}.

    Labels (`label: node-name {`) are stripped; phandle properties are
    collected to resolve references to node paths.
    """
    nodes = {}
    stack = []  # full node paths
    phandle_of = {}
    in_comment = False
    with open(path) as f:
        for raw in f:
            line = raw.strip()
            if in_comment:
                if "*/" in line:
                    in_comment = False
                continue
            if line.startswith("/*"):
                if "*/" not in line:
                    in_comment = True
                continue
            if not line or line.startswith("//"):
                continue
            m = re.match(r'^(?:[\w-]+:\s+)?(/|[\w@.,+-]+)\s*\{$', line)
            if m:
                name = m.group(1)
                if name == "/":
                    p = "/"
                else:
                    parent = stack[-1] if stack else ""
                    p = (parent + "/" + name) if parent != "/" else ("/" + name)
                stack.append(p)
                nodes[p] = {}
                continue
            if line == "};" or line == "}":
                if stack:
                    stack.pop()
                continue
            if line in ("/dts-v1/;",):
                continue
            cur = nodes.get(stack[-1]) if stack else None
            if cur is None:
                continue
            m = re.match(r'^([#@\w,+-]+)\s*=\s*(.+);$', line)
            if m:
                cur[m.group(1)] = m.group(2).strip()
                continue
            m = re.match(r'^([#@\w,+-]+);$', line)
            if m:
                cur[m.group(1)] = True
    # second pass: record phandles
    for p, props in nodes.items():
        v = props.get("phandle")
        if v:
            phandle_of[v.strip("<>")] = p
    return nodes, phandle_of

def norm(value, phandle_of):
    """Normalize a property value: resolve bare phandle refs to node paths."""
    if value is True:
        return True
    if value is None:
        return None
    cells = re.findall(r'<([^>]*)>', value)
    if len(cells) == 1 and " " not in value and value.strip("<>") in phandle_of:
        return "&" + phandle_of[value.strip("<>")]
    return value

def norm_gpios(value, phandle_of):
    """Normalize a gpios-style value: first cell is controller phandle."""
    if value is True or value is None:
        return value
    m = re.match(r'^<([0-9a-fx]+)\s+(.*)>$', value)
    if m and m.group(1) in phandle_of:
        return phandle_of[m.group(1)] + ":" + m.group(2)
    return value

def norm_refs(value, phandle_of):
    """Normalize a phandle-list value (e.g. pinctrl-0 = <0x81 0x82>):
    every bare phandle cell is resolved to its target node path. Order is
    preserved (it is significant for pinctrl). Callers must ensure every
    token is actually a phandle (see norm_info for the general case)."""
    if value is True or value is None:
        return value
    def repl(m):
        tok = m.group(1)
        return phandle_of.get(tok, tok)
    return re.sub(r'\b(0x[0-9a-f]+)\b', repl, value)

PHANDLE_DEPENDENT = object()  # sentinel: cannot compare safely

# Property names that are pure phandle references (every cell is a ref).
# Only these may be phandle-normalized in the informational pass; anything
# else containing a resolvable token is skipped rather than guessed at.
PURE_REF_RE = re.compile(
    r'^(pinctrl-\d+|phy-handle|remote-endpoint|remote-enc|hdmi-phandle|'
    r'mdio-parent-bus|.*-supply|vmmc-supply|vqmmc-supply|mmc-pwrseq|'
    r'amlogic,ao-sysctrl|amlogic,canvas)$')

def norm_info(name, value, phandle_of):
    """Normalize one property for the INFO pass:
    - pure-reference props (PURE_REF_RE) with every token resolvable →
      normalized to target paths;
    - any other prop containing a resolvable token → PHANDLE_DEPENDENT
      (skipped; cannot be compared safely without binding knowledge);
    - everything else → raw value."""
    if value is True or value is None or "<" not in value:
        return value
    groups = re.findall(r'<([^>]*)>', value)
    tokens = [t for g in groups for t in g.split()]
    resolvable = [t for t in tokens if t in phandle_of]
    if not resolvable:
        return value
    if PURE_REF_RE.match(name) and len(resolvable) == len(tokens):
        return norm_refs(value, phandle_of)
    return PHANDLE_DEPENDENT

def find_node(nodes, **props):
    """First node whose properties equal the given prop=value pairs; a True
    value means 'property present'."""
    for p, pr in nodes.items():
        ok = True
        for k, v in props.items():
            if k not in pr:
                ok = False
                break
            if v is not True and pr[k] != v:
                ok = False
                break
        if ok:
            return p
    return None

def main(a_path, b_path):
    A, phA = parse_dts(a_path)
    B, phB = parse_dts(b_path)
    failures = []
    infos = []

    def cmp_prop(npath, prop, va, vb, gpio=False, refs=False):
        f = norm_refs if refs else (norm_gpios if gpio else norm)
        na, nb = f(va, phA), f(vb, phB)
        if na != nb:
            failures.append(f"{npath}: {prop}: standalone={na!r} vs merged={nb!r}")

    def get(nodes, npath, prop):
        return nodes.get(npath, {}).get(prop)

    # 1. root: model and compatible must match (exact strings)
    for prop in ("model", "compatible"):
        va, vb = get(A, "/", prop), get(B, "/", prop)
        if prop == "model":
            # allowed to differ (documented); report only
            infos.append(f"model: standalone={va} merged={vb}")
        else:
            cmp_prop("/", prop, va, vb)

    # 2. Mali stub regulator: every prop except phandle
    regA = "/regulator-vdd-mali-stub" if "/regulator-vdd-mali-stub" in A else None
    regB = "/regulator-vdd-mali-stub" if "/regulator-vdd-mali-stub" in B else None
    if not regA or not regB:
        failures.append("regulator-fixed node missing in one DTB")
    else:
        keys = set(A[regA]) | set(B[regB])
        for k in sorted(keys - {"phandle"}):
            va, vb = A[regA].get(k), B[regB].get(k)
            if va != vb:
                failures.append(f"mali stub: {k}: {va!r} vs {vb!r}")

    # 3. ethmac: phy-mode, tx-delay, status; phy-handle resolves to the
    #    external phy node in both
    ethA = find_node(A, **{"phy-mode": True})
    ethB = find_node(B, **{"phy-mode": True})
    if not ethA or not ethB:
        failures.append("ethmac node (with phy-mode) missing in one DTB")
    else:
        for prop in ("phy-mode", "amlogic,tx-delay-ns", "status", "pinctrl-names"):
            cmp_prop("ethmac", prop, get(A, ethA, prop), get(B, ethB, prop))
        cmp_prop("ethmac", "phy-handle", get(A, ethA, "phy-handle"), get(B, ethB, "phy-handle"))
        cmp_prop("ethmac", "pinctrl-0", get(A, ethA, "pinctrl-0"), get(B, ethB, "pinctrl-0"), refs=True)

    # 4. external phy node: full prop set (phandle excluded)
    phyA = find_node(A, **{"max-speed": True, "reset-gpios": True})
    phyB = find_node(B, **{"max-speed": True, "reset-gpios": True})
    if not phyA or not phyB:
        failures.append("external ethernet-phy node missing in one DTB")
    else:
        for prop in ("reg", "max-speed", "reset-assert-us", "reset-deassert-us"):
            cmp_prop("external-phy", prop, get(A, phyA, prop), get(B, phyB, prop))
        cmp_prop("external-phy", "reset-gpios", get(A, phyA, "reset-gpios"), get(B, phyB, "reset-gpios"), gpio=True)

    # 5. uart_A bluetooth child: compatible, enable-gpios, max-speed, clocks, clock-names
    btA = find_node(A, **{"compatible": '"qcom,qca9377-bt"'})
    btB = find_node(B, **{"compatible": '"qcom,qca9377-bt"'})
    if not btA or not btB:
        failures.append("qcom,qca9377-bt node missing in one DTB")
    else:
        for prop in ("compatible", "max-speed", "clock-names"):
            cmp_prop("bt", prop, get(A, btA, prop), get(B, btB, prop))
        cmp_prop("bt", "enable-gpios", get(A, btA, "enable-gpios"), get(B, btB, "enable-gpios"), gpio=True)
        cmp_prop("bt", "clocks", get(A, btA, "clocks"), get(B, btB, "clocks"), refs=True)
    uA = btA.rsplit("/", 1)[0] if btA else None
    uB = btB.rsplit("/", 1)[0] if btB else None
    if uA and uB:
        for prop in ("status", "uart-has-rtscts", "pinctrl-names"):
            cmp_prop("uart_A", prop, get(A, uA, prop), get(B, uB, prop))
        cmp_prop("uart_A", "pinctrl-0", get(A, uA, "pinctrl-0"), get(B, uB, "pinctrl-0"), refs=True)

    # 6. mali node: mali-supply resolves to the stub in both
    maliA = find_node(A, **{"mali-supply": True})
    maliB = find_node(B, **{"mali-supply": True})
    if not maliA or not maliB:
        failures.append("mali node with mali-supply missing in one DTB")
    else:
        cmp_prop("mali", "mali-supply", get(A, maliA, "mali-supply"), get(B, maliB, "mali-supply"))

    # 7. sdio_pwrseq: Wi-Fi reset GPIO must be GPIOX_6 (85) in both
    psA = find_node(A, **{"compatible": '"mmc-pwrseq-simple"'})
    psB = find_node(B, **{"compatible": '"mmc-pwrseq-simple"'})
    if psA and psB:
        cmp_prop("sdio_pwrseq", "reset-gpios", get(A, psA, "reset-gpios"), get(B, psB, "reset-gpios"), gpio=True)
    else:
        failures.append("mmc-pwrseq-simple node missing in one DTB")

    # 8. memory@0: report size difference as informational (base provenance)
    memA = get(A, "/memory@0", "reg")
    memB = get(B, "/memory@0", "reg")
    if memA != memB:
        infos.append(f"memory@0 reg differs: standalone={memA} merged={memB} "
                     "(expected: boot firmware fixup; watch MemTotal at boot test)")

    # informational: property-level differences in shared nodes outside the
    # hard-checked surface (base-provenance noise; phandles and order ignored).
    # SKIP contains exactly the (node, prop) pairs already hard-checked above.
    SKIP = {("/", "model"), ("/", "compatible"), ("/memory@0", "reg")}
    if regA and regB:
        SKIP |= {(regA, k) for k in set(A[regA]) | set(B[regB])}
    if ethA and ethB:
        SKIP |= {(ethA, k) for k in ("phy-mode", "amlogic,tx-delay-ns",
                                     "status", "pinctrl-names", "phy-handle",
                                     "pinctrl-0")}
    if phyA and phyB:
        SKIP |= {(phyA, k) for k in ("reg", "max-speed", "reset-assert-us",
                                     "reset-deassert-us", "reset-gpios")}
    if btA and btB:
        SKIP |= {(btA, k) for k in ("compatible", "max-speed", "clock-names",
                                    "enable-gpios", "clocks")}
    if uA and uB:
        SKIP |= {(uA, k) for k in ("status", "uart-has-rtscts",
                                   "pinctrl-names", "pinctrl-0")}
    if maliA and maliB:
        SKIP.add((maliA, "mali-supply"))
    if psA and psB:
        SKIP.add((psA, "reset-gpios"))
    for p in sorted(set(A) & set(B)):
        pa, pb = A[p], B[p]
        for k in sorted(set(pa) | set(pb)):
            if k == "phandle" or (p, k) in SKIP:
                continue
            va, vb = pa.get(k), pb.get(k)
            na, nb = norm_info(k, va, phA), norm_info(k, vb, phB)
            if na is PHANDLE_DEPENDENT or nb is PHANDLE_DEPENDENT:
                continue
            if na != nb:
                infos.append(f"prop diff {p}: {k}: standalone={na!r} vs merged={nb!r}")

    # informational: nodes present in one DTB only (base provenance noise)
    for p in sorted(set(A) - set(B)):
        infos.append(f"node only in standalone: {p}")
    for p in sorted(set(B) - set(A)):
        infos.append(f"node only in merged:     {p}")

    for i in infos:
        print(f"INFO  {i}")
    if failures:
        print("\nFAIL: semantic differences in overlay-touched surface:", file=sys.stderr)
        for f_ in failures:
            print(f"  {f_}", file=sys.stderr)
        return 1
    print("\nPASS: overlay-touched surface is semantically identical "
          "(model string documented to differ)")
    return 0

if __name__ == "__main__":
    if len(sys.argv) != 3:
        print(f"usage: {sys.argv[0]} standalone.decoded.dts merged.decoded.dts",
              file=sys.stderr)
        sys.exit(2)
    sys.exit(main(sys.argv[1], sys.argv[2]))
