"""Measure dead staging bytes on R306. These are assembly experiments only."""

import argparse
import json
import os
import subprocess
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(ROOT / "scripts"))
from run_call_calibration import command_tool, sha


def shorten(text, owner, stores):
    start = text.index("\n" + owner + ":\n")
    end = text.index("; zeropage_section_end owner=function:" + owner + " kind=code", start)
    old = text[start:end]
    trial = old
    for store in stores:
        arg = "    " + store[:3] + " zeropage_call_arg_" + store[4:] + "\n"
        assert arg in trial
        trial = trial.replace(arg, "", 1)
    assert len(trial) < len(old)
    return text[:start] + trial + text[end:]


def main():
    if not __debug__:
        raise RuntimeError("requires Python assertions")
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path)
    parser.add_argument("--compiler", type=Path, default=ROOT / "zig-out/bin/zp64c")
    args = parser.parse_args()
    out = args.output.resolve()
    out.mkdir(parents=True, exist_ok=True)
    tass = command_tool("ZEROPAGE_64TASS", "64tass", "64tass")
    peddle = ROOT / "third_party/peddle"
    checker = out / "keys"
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
    prior = json.loads((HERE / "round305-screen-page.json").read_text())["experimental_size"]
    rows = []
    for name, game in [("original", "ab3"), ("idiomatic", "acc")]:
        old = out / (name + ".prg")
        src = (
            ROOT
            / "sampleapps/tictactoe"
            / ("tictactoe" + ("_idiomatic" if name == "idiomatic" else "") + ".zp64")
        )
        subprocess.run(
            [args.compiler.resolve(), "compile", src, "-o", old],
            check=True,
            capture_output=True,
            env=dict(os.environ, ZEROPAGE_64TASS=str(tass)),
        )
        expected = next(r for r in prior if r["name"] == name and r["mode"] == "packed")
        assert sha(old) == expected["prg_sha256"][1]
        text = Path(str(old) + ".asm").read_text()
        # The first of the two arg_0 stores in drawCell dies by the
        # second. Keep that second one and the final arg_1 publication.
        cell = shorten(text, "drawCell", ["sta 0"])
        board = shorten(cell, "drawBoard", ["sta 0", "stx 0+1", "sta 1", "sta 2"])
        all_args = shorten(board, "drawBoard", ["stx 1+1", "sty 3", "sta 4"])
        dead = all_args.replace("    ldx #4\n    ldx #216\n", "    ldx #216\n")
        for mode, trial, delta in [
            ("leaf", cell, 3),
            ("overwritten", board, 15),
            ("scratch", all_args, 24),
            ("register", dead, 26),
        ]:
            image = out / f"{name}-{mode}.prg"
            asm = image.with_suffix(".asm")
            asm.write_text(trial)
            subprocess.run([tass, "--m65xx", "--cbm-prg", "-q", "-o", image, asm], check=True)
            assert old.stat().st_size - image.stat().st_size == delta
            result = subprocess.check_output([checker, old, image, game], text=True)
            cases, before, after, slower, peak, calls, events = map(int, result.split())
            assert cases == 272 and before == expected["cycles"][1] and calls == 32904 and peak == 16
            rows.append(
                {
                    "name": name,
                    "mode": mode,
                    "removed": delta,
                    "prg_bytes": [old.stat().st_size, image.stat().st_size],
                    "cycles": [before, after],
                    "slower": slower,
                    "cases": cases,
                    "peak": peak,
                    "calls": calls,
                    "events": events,
                    "prg_sha256": [sha(old), sha(image)],
                }
            )
    print(json.dumps(rows, indent=2))


if __name__ == "__main__":
    main()
