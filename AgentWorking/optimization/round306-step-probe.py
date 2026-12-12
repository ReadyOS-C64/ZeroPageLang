"""Measure the isolated step clone and surrounding dead fill on the R306 pair."""

import argparse
import json
import os
import subprocess
import sys
from functools import cache
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(ROOT / "scripts"))
from call_calibration_measure import labels
from run_call_calibration import command_tool, sha
from verify_private_placement import bind


def arrange(name, old, plan, out, tass, checker):
    symbols = labels(Path(str(old) + ".labels"))
    raw = bytes(0x7FF) + old.read_bytes()
    assembly = Path(str(old) + ".asm").read_text()
    names = sorted(
        [
            "glyphColor",
            "drawBoard",
            "drawCell",
            "renderMode",
            "renderMessage",
            "renderOutcome",
            "render",
            "handleKey",
        ],
        key=symbols.get,
    )
    groups = [symbols[n] for n in names] + [len(raw)]
    offsets = [assembly.index("; zeropage_section_begin owner=function:" + n + " kind=code") for n in names]
    offsets.append(assembly.index("; module rodata constants", offsets[-1]))
    table = "zeropage_loop_step_drawCell_pixelOffset_8_"
    assert symbols[table + "steps"] - symbols[table + "entry"] == 53
    first = assembly.index("; zeropage_section_begin owner=compiler:loop_step_pixelOffset kind=code")
    end = assembly.index("; zeropage_section_begin owner=compiler:loop_step_pixelOffset kind=rodata")
    assert first < end < offsets[0]
    lines = plan.read_text().splitlines()
    constraints = [[] for _ in names]

    def constrain(start, dest):
        i = next(i for i in range(len(names)) if groups[i] <= start < groups[i + 1])
        assert groups[i] <= dest < groups[i + 1]
        if (start + 2) >> 8 == dest >> 8:
            constraints[i].append((start + 2 - groups[i], dest - groups[i]))

    for line in lines[1 : 1 + int(lines[0])]:
        _, _pc0, pc, w, _owner = map(int, line.split())
        if pc == 65536 or pc < groups[0] or (raw[pc] & 31) != 16:
            continue
        assert w == 2
        constrain(pc, pc + 2 + int.from_bytes(raw[pc + 1 : pc + 2], "little", signed=True))
    if name == "original":
        for label in ("drawBoard_board_cells", "render_board"):
            base = symbols[label]
            constrain(base - 2, base + 8)

    @cache
    def place(pc, remaining):
        if not remaining:
            return ()
        for i in remaining:
            if any((pc + a) >> 8 != (pc + b) >> 8 for a, b in constraints[i]):
                continue
            tail = place(pc + groups[i + 1] - groups[i], tuple(j for j in remaining if j != i))
            if tail is not None:
                return (i, *tail)
        return None

    for mode, saved in [("raw", 53), ("clone", 53), ("fill", 63), ("both", 87)]:
        header = assembly[:first] + assembly[end : offsets[0]]
        if saved >= 63:
            header = header.replace("; fixed-extent loop word recurrence bytes=62\n    .fill 10,0\n", "")
        if saved == 87:
            base = header.index("; native spill forwarding owner=pixelOffset")
            stop = header.index("; zeropage_section_begin owner=compiler:selector_add_", base)
            header = header[:base] + header[stop:]
        original = tuple(range(len(names)))
        order = original if mode == "raw" else place(groups[0] - saved, original)
        if not order:
            yield {"name": name, "mode": mode, "packed": False}
            continue
        image = out / f"{name}-{mode}.prg"
        asm = image.with_suffix(".asm")
        asm.write_text(
            header + "".join(assembly[offsets[i] : offsets[i + 1]] for i in order) + assembly[offsets[-1] :]
        )
        subprocess.run([tass, "--m65xx", "--cbm-prg", "-q", "-o", image, asm], check=True)
        assert old.stat().st_size - image.stat().st_size == saved
        result = subprocess.check_output(
            [checker, old, image, format(symbols["main_game"], "x")], text=True
        )
        cases, before, after, slower, peak, calls, events = map(int, result.split())
        assert cases == 272 and peak == 16 and calls == 32904
        yield {
            "name": name,
            "mode": mode,
            "packed": mode != "raw",
            "order": [names[i] for i in order],
            "removed": saved,
            "prg_bytes": [old.stat().st_size, image.stat().st_size],
            "prg_sha256": [sha(old), sha(image)],
            "cycles": [before, after],
            "slower": slower,
            "cases": cases,
            "peak": peak,
            "calls": calls,
            "events": events,
        }


def main():
    if not __debug__:
        raise RuntimeError("requires Python assertions")
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path, help="directory populated by verify_private_placement.py")
    args = parser.parse_args()
    out = args.output.resolve()
    peddle = ROOT / "third_party/peddle"
    checker = out / "step-keys"
    subprocess.run(
        [
            os.environ.get("CXX", "c++"),
            "-O2",
            "-std=c++20",
            "-I",
            peddle,
            "-I",
            peddle / "Peddle",
            HERE / "round287-tail-keys.cpp",
            *sorted((peddle / "Peddle").glob("*.cpp")),
            "-o",
            checker,
        ],
        check=True,
    )
    tass = command_tool("ZEROPAGE_64TASS", "64tass", "64tass")
    prior = json.loads((HERE / "round305-screen-page.json").read_text())
    rows = []
    for i, name in enumerate(("original", "idiomatic"), 39):
        plan = out / f"step-{name}.plan"
        before, after = [out / f"{stage}-emissions/{i}/workload.prg" for stage in ("before", "after")]
        bind(name, before, after, plan, prior)
        rows.extend(arrange(name, after, plan, out, tass, checker))
    print(json.dumps(rows, indent=2))


if __name__ == "__main__":
    main()
