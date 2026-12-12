"""Exercise assembled record clears at every size and across branch page boundaries."""

from pathlib import Path
import argparse, ctypes as c, json, os, subprocess, sys

parser = argparse.ArgumentParser(description=__doc__)
for field in ("before", "after", "output"):
    parser.add_argument("--" + field, type=Path, required=True)
parser.add_argument(
    "--application", type=Path, default=Path("../sidetris-compiler-comparison")
)
args = parser.parse_args()
sys.path.insert(0, str(args.application.resolve() / "scripts"))
import native

w = args.output.resolve()
w.mkdir(exist_ok=True, parents=True)
tool = Path("../zeropage-tooling/bin/64tass")
tass = os.environ.get("ZEROPAGE_64TASS") or (
    str(tool.resolve()) if tool.is_file() else "64tass"
)


def compile_case(n, phase, video):
    source = w / "input.zp64"
    body = ",".join(["0"] * (n - 2))
    source.write_text(
        "const Entry = struct {key:u16, data:["
        + str(n - 2)
        + "]u8};\nexport fn main() void {var r = Entry{.key=0,.data=[_]u8{"
        + body
        + "}}; r.key = 5;"
        + ("const screen: [*]volatile u8 = @ptrFromInt(1024); screen[r.key] = 7;" if video else "")
        + "}\n"
    )
    out = w / (phase + ".prg")
    subprocess.run(
        [getattr(args, phase).resolve(), "compile", source, "-o", out],
        check=True,
        capture_output=True,
        env=dict(os.environ, ZEROPAGE_64TASS=tass),
    )
    asm = Path(str(out) + ".asm").read_text()
    block, marker, _ = asm.split("\nmain:\n", 1)[1].partition("    lda #5\n")
    assert marker
    return block.removesuffix("    ldx #0\n")


def run(n, blocks, org):
    asm = w / "check.asm"
    end = org + 0x600
    asm.write_text(
        "* = $0801\nmain_r = $083d\nmain_r_key = main_r\nmain_r_data = main_r+2\n.fill 512,$a5\n* = "
        + str(org)
        + "\noriginal:\n"
        + blocks[0]
        + "orig_stop:\n    rts\n* = "
        + str(end)
        + "\ncandidate:\n"
        + blocks[1]
        + "new_stop:\n    rts\n"
    )
    prg = w / "check.prg"
    label = w / "sites"
    subprocess.run(
        [
            tass,
            "--m65xx",
            "-q",
            "--cbm-prg",
            "--vice-labels",
            "-l",
            label,
            "-o",
            prg,
            asm,
        ],
        check=True,
    )
    symbols = native.labels(label)
    raw = prg.read_bytes()
    result = []
    for head, stop in [("original", "orig_stop"), ("candidate", "new_stop")]:
        start, finish = symbols[head], symbols[stop]
        traces = []

        @native.HOOK
        def hook(pc, a, x, y, p, sp, inst, cycles, memory):
            traces.append(((a, x, y, p, sp), cycles, bytes(memory[:65536])))
            return 0

        pcs = (c.c_uint16 * 2)(start, finish)
        memory = (c.c_uint8 * 65536)()
        stats = (c.c_uint64 * 6)()
        status = native.CPU.odin64_run_hooks(
            raw, len(raw), start, 50000, memory, stats, pcs, 2, hook
        )
        assert status == 0 and len(traces) == 2
        a, z = traces
        assert z[2] == a[2][:0x83D] + bytes(n) + a[2][0x83D + n :]
        result.append((z[0], z[1] - a[1], finish - start))
    old, new = result
    assert old[0] == new[0] and new[1] <= old[1] and new[2] <= old[2], (n, result)
    assert old[1:] == (6 * n, 5 * n)
    return [new[1], new[2]]


rows = []
fallbacks = 0
for n in range(3, 257):
    for video in (False, True):
        blocks = [compile_case(n, phase, video) for phase in ("before", "after")]
        old, new = [(w / (phase + ".prg")).read_bytes() for phase in ("before", "after")]
        if "zeropage_record_clear_loop:" not in blocks[1]:
            assert old == new, (n, video)
            assert blocks[0] == blocks[1], (n, video)
            fallbacks += 1
            continue
        low, high = [run(n, blocks, org) for org in (0x1000, 0x10F0)]
        assert len(old) - len(new) == 5 * n - low[1], (n, video)
        rows.append(dict(n=n, video=video, prg_bytes=[len(old), len(new)], same_page=low, cross_page=high))
assert len(rows) + fallbacks == 508
assert [r["n"] for r in rows if r["video"]] == list(range(14, 257))
assert all(r["cross_page"][0] > r["same_page"][0] for r in rows)
print("selected", len(rows), "fallbacks", fallbacks, "first", rows[0], "last", rows[-1])
(w / "grid.json").write_text(json.dumps(dict(fallbacks=fallbacks, rows=rows)))
