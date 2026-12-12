"""Measure a conditional game-pointer invariant on linked images from round325-record-replay.py."""

import argparse
from pathlib import Path
import sys, os, subprocess, json

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("--replay", type=Path, required=True)
parser.add_argument(
    "--absolute", action="store_true",
    help="Assume the only possible pointer is the linked main_state address",
)
parser.add_argument(
    "--application", type=Path, default=Path("../sidetris-compiler-comparison")
)
args = parser.parse_args()
s = args.application.resolve()
sys.path[:0] = [str(s / "scripts"), str(s / "tests")]
import native, check

root = args.replay.resolve()
tool = Path("../zeropage-tooling/bin/64tass")
tass = os.environ.get("ZEROPAGE_64TASS") or (
    str(tool.resolve()) if tool.is_file() else "64tass"
)
packet = """    lda clearColumns_game
    sta zeropage_ptr_tmp
    lda clearColumns_game+1
    sta zeropage_ptr_tmp+1
"""
def alternate_record(img):
    # Exercise the hidden precondition with a valid second object. The normal
    # game driver always sets clearColumns_game to main_state.
    c = native.c
    target, driver, result = 0x6000, 0x7000, 0x7100
    assert img.end < target
    addr = img.names["clearColumns_game"]
    start = img.names["main_state"]
    offset = img.names["main_state_board"] - start
    assert offset == 35
    absolute = lambda a: a.to_bytes(2, "little")
    code = (
        bytes([0xD8, 0xA9, target & 255, 0x8D]) + absolute(addr)
        + bytes([0xA9, target >> 8, 0x8D]) + absolute(addr + 1)
        + bytes([0x20]) + absolute(img.proc("clear_columns"))
        + bytes([0x8D]) + absolute(result) + bytes([0x60])
    )
    raw = bytearray(img.raw) + bytes(driver - img.end) + code
    loc = target + offset - img.load + 2
    raw[loc : loc + 200] = bytes([1]) * 200
    mem = (c.c_uint8 * 65536)()
    stats = (c.c_uint64 * 6)()
    rc = native.CPU.odin64_run(bytes(raw), len(raw), driver, 100000, mem, stats)
    assert rc == 0
    assert bytes(mem[start : start + 254]) == bytes(254)
    return dict(returned=mem[result], occupied=sum(mem[target + offset : target + offset + 200]))


label_root = "absolute-trial" if args.absolute else "pointer-trial"
rows = []
for name in ("matched", "matched-tuned"):
    native.ROOT = root / "metrics/after"
    base = native.Image("zeropage", name)
    src = (base.folder / "sidetris.prg.asm").read_text()
    begin = src.index("clearColumns:\n") + len("clearColumns:\n")
    end = src.index(
        "; zeropage_section_end owner=function:clearColumns kind=code", begin
    )
    body = src[begin:end]
    count = body.count(packet)
    assert count >= 2 and "    jsr " not in body
    # The benchmark gives the procedure a stable pointer to a disjoint
    # record. This is a performance experiment under that input assumption.
    rewritten = body.replace(packet, "")
    if args.absolute:
        # Retain Y computation, including 8-bit wrap and decimal behavior.
        # Only the base is fixed. The harness supplies that exact object.
        assert rewritten.count("(zeropage_ptr_tmp),y") == count
        rewritten = rewritten.replace("(zeropage_ptr_tmp),y", "main_state,y")
        assert "zeropage_ptr_tmp" not in rewritten
    else:
        rewritten = packet + rewritten
    variant = src[:begin] + rewritten + src[end:]
    native.ROOT = root / label_root
    folder = native.ROOT / "zeropage" / name
    folder.mkdir(parents=True, exist_ok=True)
    asm = folder / "sidetris.prg.asm"
    asm.write_text(variant)
    subprocess.run(
        [
            tass,
            "--m65xx",
            "-q",
            "--cbm-prg",
            "--vice-labels",
            "-l",
            folder / "sidetris.prg.labels",
            "-o",
            folder / "sidetris.prg",
            asm,
        ],
        check=True,
    )
    trial = native.Image("zeropage", name)
    assert all(i.names["main_game"] - i.names["main_state"] == 254 for i in (base, trial))
    tests = check.test(trial)
    assert tests == 1740
    different = [alternate_record(i) for i in (base, trial)]
    assert different[0] == dict(returned=20, occupied=0)
    if args.absolute:
        assert different[1] == dict(returned=0, occupied=200)
    else:
        assert different[0] == different[1]
    row = dict(
        name=name,
        alternate_record=different,
        sites=count,
        prg_bytes=[len(i.raw) for i in (base, trial)],
        hashes=[i.hash for i in (base, trial)],
        assertions=tests,
        cases=[],
    )
    for label, columns in [
        ("empty", []),
        ("full", range(20)),
        ("four", [0, 1, 18, 19]),
        ("one", [19]),
        ("middle", [8, 9]),
        ("alternating", range(0, 20, 2)),
    ]:
        board = [int(x in columns) for y in range(10) for x in range(20)]
        runs = [
            i.run("clear_columns", board=board, profile=True) for i in (base, trial)
        ]
        assert all(r["return"] == len(columns) for r in runs)
        states = [
            r["memory"][i.names["main_state"] : i.names["main_game"]]
            for i, r in zip((base, trial), runs)
        ]
        assert states[0] == states[1]
        times = [r["body"]["cycles"] for r in runs]
        row["cases"].append(dict(name=label, cycles=times))
        print(name, label, times)
    rows.append(row)
(root / (label_root + ".json")).write_text(json.dumps(rows, indent=2) + "\n")
