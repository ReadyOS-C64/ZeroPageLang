"""Measure store forwarding and a dedicated first iteration in the R309 images."""

import argparse
import importlib.util
import json
import subprocess
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(ROOT / "scripts"))
from call_calibration_measure import labels
from run_call_calibration import command_tool, sha

spec = importlib.util.spec_from_file_location("scratch", HERE / "round307-scratch-probe.py")
scratch = importlib.util.module_from_spec(spec)
spec.loader.exec_module(scratch)
replace = scratch.replace


def variants(source):
    # Move private publications beside their producers. glyphColor does
    # not write X or read these formals. Keep the high argument store.
    text = source
    for src, dst, target, reg in [
        ("drawCell_base", "pixelOffset_base", "drawCell_base", "a"),
        ("drawCell_base+1", "pixelOffset_base+1", "drawCell_base+1", "x"),
        ("drawCell_cell", "glyphFilled_cell", "glyphColor_cell", "a"),
        ("drawCell_selected", "glyphFilled_selected", "glyphColor_selected", "a"),
    ]:
        text = replace(text, f"    lda {src}\n    sta {dst}\n", "")
        store = f"    st{reg} {target}\n"
        text = replace(text, store, store + f"    st{reg} {dst}\n")
    text = replace(text, "    ldx drawCell_base+1\n    stx zeropage_call_arg_0+1\n",
                   "    stx zeropage_call_arg_0+1\n")
    # Keep addresses stable for the first measurement.
    text = replace(text, "    jmp zeropage_forward_leaf\n    .fill 3,0\n", "")
    text = replace(text, "    jmp zeropage_forward_staged\n", "    jmp zeropage_forward_staged\n    .fill 18,0\n")
    text = replace(text, "; exact flag flow owner=drawCell", "    .fill 3,0\n; exact flag flow owner=drawCell")
    yield "forward", text
    # Binary mode enters the rotated loop once and exits directly.
    # Decimal mode still dispatches to the original source function.
    prefix = "zeropage_loop_inline_drawCell_pixelOffset_8_"
    first = text.index("for_8_top:\n")
    stop = text.index(prefix + "decimal:\n", first)
    seed = f"""    clc
    lda #153
    adc #1
    bcs for_8_top
    ldy #0
    ldx pixelOffset_base+1
    lda pixelOffset_base
    jmp {prefix}binary
for_8_top:
    lda drawCell_for_8_index
    cmp #9
    bcc for_8_body
    jmp for_8_done
for_8_body:
    sta drawCell_pixel
    sta pixelOffset_pixel
    jmp {prefix}decimal
    .fill 33,0
"""
    yield "forward_seed", text[:first] + seed + text[stop:]


def main():
    if not __debug__:
        raise RuntimeError("requires assertions")
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path, help="R309 verification output directory")
    out = parser.parse_args().output.resolve()
    oracle = scratch.instrument(out)
    tass = command_tool("ZEROPAGE_64TASS", "64tass", "64tass")
    rows = []
    for i, name in enumerate(("original", "idiomatic"), 39):
        before = out / f"after-emissions/{i}/workload.prg"
        symbols = Path(str(before) + ".labels")
        game = format(labels(symbols)["main_game"], "x")
        for mode, text in variants(Path(str(before) + ".asm").read_text()):
            base = out / f"{name}-{mode}"
            asm, after, syms = [base.with_suffix(ext) for ext in (".asm", ".prg", ".labels")]
            asm.write_text(text)
            subprocess.run([tass, "--m65xx", "--cbm-prg", "-q", "--vice-labels", "-l", syms,
                            "-o", after, asm], check=True)
            assert before.stat().st_size == after.stat().st_size, after.stat().st_size - before.stat().st_size
            result = list(map(int, subprocess.check_output(
                [oracle, before, after, game, *scratch.slots(symbols), *scratch.slots(syms)]).split()))
            diff, stops, cases, left, right, slower, peak, calls, events = result[:12], *result[12:]
            assert not any(diff) and cases == 272 and stops == 1251 and slower == 0
            rows.append(dict(name=name, mode=mode, cases=cases, stops=stops, scratch_differences=diff,
                             cycles=[left, right], slower=slower, peak=peak, calls=calls, events=events,
                             prg_bytes=[before.stat().st_size, after.stat().st_size],
                             prg_sha256=[sha(before), sha(after)]))
    print(json.dumps(rows, indent=2))


if __name__ == "__main__":
    main()
