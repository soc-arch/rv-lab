# =============================================================================
# HY-RV | lib2v
# Description: Generate zero-delay Verilog models of standard cells from a Liberty (.lib) file.
#
# Purpose: Computer architecture and RTL design education and lab exercises.
# Maintained by: DSAL (Digital System Architecture Lab), Hanyang University
# Website: https://dsa.hanyang.ac.kr
# Supervisor: Prof. Ji-Hoon Kim (jhoonkim@hanyang.ac.kr)
#
# AI tools such as Codex or Claude may have assisted in creating or modifying
# this file. See the applicable manifests and verification records for
# file-specific provenance, revision history, and validation evidence.
# Preserve existing license, copyright, and original author notices.
# =============================================================================

"""The educational kit ships no Verilog simulation models for its cells, so the
Lab 13 gate-level simulation builds them from the Liberty file: every output
pin's `function`, `ff` (flip-flop with optional clear/preset) and `latch` group,
plus the integrated clock-gating cells. The models are functional and
zero-delay: good for checking the netlist's function and for counting toggles,
not for timing.

    python3 lib2v.py <cells.lib> <out.v> [--only CELL ...] [--skip GLOB ...]

Cells the generator cannot model are listed in the output header; a netlist that
uses one of them fails to compile instead of simulating wrongly.
"""
from __future__ import annotations

import argparse
import fnmatch
import re
import sys


# ---------------------------------------------------------------- Liberty groups
def strip_comments(text):
    text = re.sub(r"/\*.*?\*/", " ", text, flags=re.S)
    return text.replace("\\\n", " ")


def groups(text, keyword):
    """Yield (name, body) for every top-level `keyword (name) { body }` in text."""
    pattern = re.compile(r"\b" + keyword + r"\s*\(\s*\"?([^\")]*)\"?\s*\)\s*\{")
    pos = 0
    while True:
        m = pattern.search(text, pos)
        if not m:
            return
        depth, i = 1, m.end()
        while depth:
            c = text[i]
            depth += (c == "{") - (c == "}")
            i += 1
        yield m.group(1).strip(), text[m.end():i - 1]
        pos = i


def direct(body):
    """The body with nested groups removed: only this group's own attributes."""
    out, depth = [], 0
    for c in body:
        if c == "{":
            depth += 1
        elif c == "}":
            depth -= 1
        elif depth == 0:
            out.append(c)
    return "".join(out)


def attr(body, name):
    m = re.search(r"\b" + name + r"\s*:\s*\"?([^\";]*)\"?\s*;", direct(body))
    return m.group(1).strip() if m else None


# ---------------------------------------------------------------- expressions
TOKEN = re.compile(r"\s*([A-Za-z_][A-Za-z0-9_\[\]]*|[01]|[!'*&+|^()])")


class ExprError(ValueError):
    pass


def to_verilog(expr):
    """Liberty boolean -> fully parenthesized Verilog. Precedence, high to low:
    postfix ' and prefix !, then ^, then AND (* & or a space), then OR (+ |)."""
    text, tokens, pos = expr.strip(), [], 0
    while pos < len(text):
        m = TOKEN.match(text, pos)
        if not m:
            raise ExprError(f"cannot parse {expr!r} at {text[pos:]!r}")
        tokens.append(m.group(1))
        pos = m.end()
        while pos < len(text) and text[pos].isspace():
            pos += 1
    tokens.append(None)
    i = 0

    def peek():
        return tokens[i]

    def take():
        nonlocal i
        i += 1
        return tokens[i - 1]

    def primary():
        t = take()
        if t == "(":
            v = or_expr()
            if take() != ")":
                raise ExprError(f"missing ')' in {expr!r}")
            return v
        if t == "!":
            return f"(~{postfix(primary())})"
        if t in ("0", "1"):
            return "1'b" + t
        if t is None or not re.match(r"[A-Za-z_]", t):
            raise ExprError(f"unexpected {t!r} in {expr!r}")
        return t

    def postfix(v):
        while peek() == "'":
            take()
            v = f"(~{v})"
        return v

    def unary():
        return postfix(primary())

    def xor_expr():
        v = unary()
        while peek() == "^":
            take()
            v = f"({v} ^ {unary()})"
        return v

    def and_expr():
        v = xor_expr()
        while peek() in ("*", "&") or (peek() is not None and (re.match(r"[A-Za-z_(!01]", peek()))):
            if peek() in ("*", "&"):
                take()
            v = f"({v} & {xor_expr()})"
        return v

    def or_expr():
        v = and_expr()
        while peek() in ("+", "|"):
            take()
            v = f"({v} | {and_expr()})"
        return v

    v = or_expr()
    if peek() is not None:
        raise ExprError(f"trailing {peek()!r} in {expr!r}")
    return v


# ---------------------------------------------------------------- cells
class Unsupported(Exception):
    pass


def model(name, body):
    pins = {}
    for pin, pbody in groups(body, "pin"):
        pins[pin] = pbody
    if not pins or re.search(r"\bbus\s*\(", body):
        raise Unsupported("no pins or bus pins")
    inputs = [p for p, b in pins.items() if attr(b, "direction") == "input"]
    outputs = [p for p, b in pins.items() if attr(b, "direction") == "output"]
    style = attr(body, "clock_gating_integrated_cell")
    if style:
        return clock_gate(name, style, pins, inputs, outputs)
    if any(attr(b, "direction") not in ("input", "output") for b in pins.values()):
        raise Unsupported("inout or internal pin")
    if any(attr(pins[p], "three_state") for p in outputs):
        raise Unsupported("three-state output")
    seq = list(groups(body, "ff")) + list(groups(body, "latch"))
    tables = list(groups(body, "statetable"))
    lines = [f"module {name} ({', '.join(inputs + outputs)});"]
    lines += [f"    input {p};" for p in inputs] + [f"    output {p};" for p in outputs]
    if tables:
        raise Unsupported("statetable cell")
    if len(seq) > 1:
        raise Unsupported("more than one ff/latch group")
    elif seq:
        kind = "ff" if list(groups(body, "ff")) else "latch"
        names, sbody = seq[0]
        iq, iqn = [s.strip().strip('"') for s in names.split(",")]
        if re.search(r"\(NRESTORE|SAVE|RETN", sbody):
            raise Unsupported("retention state")
        clear, preset = attr(sbody, "clear"), attr(sbody, "preset")
        var1, var2 = attr(sbody, "clear_preset_var1"), attr(sbody, "clear_preset_var2")
        lines.append(f"    reg {iq};")
        if clear:
            lines.append(f"    wire hyrv_clr = {to_verilog(clear)};")
        if preset:
            lines.append(f"    wire hyrv_pre = {to_verilog(preset)};")
        if kind == "ff":
            clocked_on, next_state = attr(sbody, "clocked_on"), attr(sbody, "next_state")
            if not clocked_on or not next_state:
                raise Unsupported("ff without clocked_on/next_state")
            if clear and preset:
                # An edge-triggered process cannot model releasing one control
                # while the other stays active; better a missing model than a wrong one.
                raise Unsupported("ff with both clear and preset")
            lines.append(f"    wire hyrv_clk = {to_verilog(clocked_on)};")
            events = ["posedge hyrv_clk"] + (["posedge hyrv_clr"] if clear else []) + (["posedge hyrv_pre"] if preset else [])
            lines.append(f"    always @({' or '.join(events)})")
            branches = async_branches(iq, clear, preset, var1)
            lines += branches + [f"        {'else ' if branches else ''}{iq} <= {to_verilog(next_state)};"]
        else:
            enable, data_in = attr(sbody, "enable"), attr(sbody, "data_in")
            if not enable or not data_in:
                raise Unsupported("latch without enable/data_in")
            lines.append("    always @*")
            branches = async_branches(iq, clear, preset, var1, blocking=True)
            lines += branches + [f"        {'else ' if branches else ''}if ({to_verilog(enable)}) {iq} = {to_verilog(data_in)};"]
        # IQN is the complement, except while clear and preset are both active.
        iqn_value = f"(~{iq})"
        if clear and preset and var2 in ("L", "H"):
            iqn_value = f"((hyrv_clr & hyrv_pre) ? 1'b{1 if var2 == 'H' else 0} : (~{iq}))"
        lines.append(f"    wire {iqn} = {iqn_value};")
    for p in outputs:
        function = attr(pins[p], "function")
        if function is None:
            raise Unsupported(f"output {p} has no function")
        lines.append(f"    assign {p} = {to_verilog(function)};")
    lines.append("endmodule\n")
    return "\n".join(lines)


def async_branches(iq, clear, preset, var1, blocking=False):
    op = "=" if blocking else "<="
    out = []
    if clear and preset:
        both = {"L": "1'b0", "H": "1'b1"}.get(var1)
        if both is None:
            raise Unsupported("clear_preset_var1 other than L/H")
        out.append(f"        if (hyrv_clr && hyrv_pre) {iq} {op} {both};")
    if clear:
        out.append(f"        {'else ' if out else ''}if (hyrv_clr) {iq} {op} 1'b0;")
    if preset:
        out.append(f"        {'else ' if out else ''}if (hyrv_pre) {iq} {op} 1'b1;")
    return out


def clock_gate(name, style, pins, inputs, outputs):
    """Integrated clock gate: a latch holds the enable while the clock is in its
    active phase, so the gated clock cannot glitch. posedge cells: the latch is
    open while CLK is low. precontrol: the test enable goes through the latch;
    postcontrol: it is ORed in after the latch (the output function says how)."""
    def flagged(flag):
        return [p for p in inputs if attr(pins[p], flag) == "true"]
    clock, enable, test = flagged("clock_gate_clock_pin"), flagged("clock_gate_enable_pin"), flagged("clock_gate_test_pin")
    internal = [p for p, b in pins.items() if attr(b, "direction") == "internal"]
    if len(clock) != 1 or len(enable) != 1 or len(internal) != 1 or len(outputs) != 1:
        raise Unsupported("clock gate with unexpected pins")
    if not style.startswith(("latch_posedge", "latch_negedge")):
        raise Unsupported(f"clock gate style {style}")
    data = enable + (test if "precontrol" in style else [])
    open_when = f"~{clock[0]}" if style.startswith("latch_posedge") else clock[0]
    function = attr(pins[outputs[0]], "state_function") or attr(pins[outputs[0]], "function")
    if not function:
        raise Unsupported("clock gate output without function")
    return "\n".join([f"module {name} ({', '.join(inputs + outputs)});"]
                     + [f"    input {p};" for p in inputs] + [f"    output {outputs[0]};",
                        f"    reg {internal[0]};",
                        f"    always @* if ({open_when}) {internal[0]} = {' | '.join(data)};",
                        f"    assign {outputs[0]} = {to_verilog(function)};", "endmodule\n"])


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("liberty")
    ap.add_argument("output")
    ap.add_argument("--skip", action="append", default=[], help="cell name glob not to model")
    args = ap.parse_args(argv)
    with open(args.liberty, errors="replace") as source:
        text = strip_comments(source.read())
    lib = next(groups(text, "library"))
    models, skipped = [], []
    for name, body in groups(lib[1], "cell"):
        if any(fnmatch.fnmatch(name, g) for g in args.skip):
            skipped.append((name, "dont_use"))
            continue
        try:
            models.append(model(name, body))
        except (Unsupported, ExprError) as why:
            skipped.append((name, str(why)))
    header = [f"// Generated by synth/tools/lib2v.py from {lib[0]}. Zero-delay functional models.",
              f"// {len(models)} cells modeled; not modeled (a netlist using one fails to compile):"]
    header += [f"//   {n}: {why}" for n, why in skipped]
    with open(args.output, "w") as out:
        # Verilator: do not trace inside the cells; the nets between them are
        # traced in the netlist's own modules, which is what power analysis reads.
        out.write("\n".join(header) + "\n/*verilator tracing_off*/\n\n" + "\n".join(models)
                  + "/*verilator tracing_on*/\n")
    print(f"lib2v: {len(models)} cell models, {len(skipped)} skipped -> {args.output}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
