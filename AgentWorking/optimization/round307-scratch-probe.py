"""Recheck R306 assembly trials at GETIN, including all 12 argument scratch bytes."""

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


def replace(text, old, new):
    assert text.count(old) == 1, old
    return text.replace(old, new)


def instrument(out):
    # Keep the historical checker and every original assertion intact.
    src = (HERE / "round287-tail-keys.cpp").read_text()
    src = replace(src, "U peak, calls;", """U peak, calls;
    std::array<unsigned, 6> slots;
    Bytes values;""")
    src = replace(src, "cuts.clear();", "values.clear(); cuts.clear();")
    src = replace(src, "assert(word(game+64)==game);", """assert(word(game+64)==game);
                for (auto s : slots) {
                    values.push_back(memory[s]);
                    values.push_back(memory[s + 1]);
                }""")
    src = replace(src, "assert(argc==4);", "assert(argc==16);")
    src = replace(src, "U count=0,before=0", """std::array<unsigned, 12> mismatches{};
    U stops = 0;
    for (U i = 0; i < 6; i++) {
        a.slots[i] = std::stoul(argv[4 + i], nullptr, 16);
        b.slots[i] = std::stoul(argv[10 + i], nullptr, 16);
    }
    U count=0,before=0""")
    src = replace(src, "count++;before+=l;", """assert(a.values.size() == b.values.size());
        stops += a.values.size() / 12;
        for (U i = 0; i < a.values.size(); i++)
            mismatches[i % 12] += a.values[i] != b.values[i];
        count++;before+=l;""")
    src = replace(src, "std::cout<<count", """for (auto v : mismatches) std::cout << v << " ";
    std::cout << stops << " ";
    std::cout<<count""")
    path = out / "scratch.cpp"
    path.write_text(src)
    ped = ROOT / "third_party/peddle"
    exe = out / "scratch"
    subprocess.run([os.environ.get("CXX", "c++"), "-O2", "-std=c++20", "-I", ped, "-I", ped / "Peddle",
                    path, *sorted((ped / "Peddle").glob("*.cpp")), "-o", exe], check=True)
    return exe


def slots(path):
    labels = {line.split()[2]: line.split()[1] for line in path.read_text().splitlines()
              if "zeropage_call_arg_" in line}
    return [labels[".zeropage_call_arg_" + str(i)] for i in range(6)]


def trials(text):
    yield "overwritten", text
    text = replace(text, "    ldx #4\n    ldx #216\n", "    ldx #216\n")
    yield "reload", text
    # Both values are already in the right register during loop setup.
    for op, target, arg in [("stx", "color+1", "1+1"), ("sta", "cursor", "4")]:
        store = f"    {op} zeropage_call_arg_{arg}\n"
        source = f"    {op} drawCell_{target}\n"
        marker = "    jmp zeropage_scheduled_call_drawBoard_9\n" if arg == "4" else ""
        text = replace(text, store + marker, marker)
        text = replace(text, source, source + store)
    yield "hoist", text
    # Only valid if X, A and flags have no observer at the private entry.
    text = replace(text, "    sta drawBoard_i+1\n; loop call scheduling owner=drawBoard callee=drawCell bytes=7\n    ldx #216\n",
                   "    sta drawBoard_i+1\n; loop call scheduling owner=drawBoard callee=drawCell bytes=7\n")
    text = replace(text, "    lda drawBoard_cursor\n    jmp zeropage_scheduled_call_drawBoard_9\n",
                   "    jmp zeropage_scheduled_call_drawBoard_9\n")
    yield "hoist_and_drop", text


def main():
    if not __debug__:
        raise RuntimeError("requires Python assertions")
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path)
    parser.add_argument("--compiler", type=Path, default=ROOT / "zig-out/bin/zp64c")
    args = parser.parse_args()
    out = args.output.resolve()
    out.mkdir(parents=True, exist_ok=True)
    old = json.loads(subprocess.check_output([sys.executable, "-B", HERE / "round306-argument-probe.py",
                                              out, "--compiler", args.compiler.resolve()]))
    exe = instrument(out)
    tass = command_tool("ZEROPAGE_64TASS", "64tass", "64tass")
    rows = []
    for name, game in [("original", "ab3"), ("idiomatic", "acc")]:
        before = out / (name + ".prg")
        variants = dict(trials((out / (name + "-overwritten.asm")).read_text()))
        for mode in ("scratch", "register"):
            variants[mode] = (out / f"{name}-{mode}.asm").read_text()
        for mode, text in variants.items():
            base = out / f"{name}-{mode}"
            asm, after, labels = [base.with_suffix(ext) for ext in (".asm", ".prg", ".labels")]
            asm.write_text(text)
            subprocess.run([tass, "--m65xx", "--cbm-prg", "-q", "--vice-labels", "-l", labels,
                            "-o", after, asm], check=True)
            result = list(map(int, subprocess.check_output(
                [exe, before, after, game, *slots(Path(str(before) + ".labels")), *slots(labels)]).split()))
            diff, stops, cases, left, right, slower, peak, calls, events = result[:12], *result[12:]
            assert cases == 272 and stops == 1251
            if mode in ("scratch", "register", "overwritten"):
                ref = next(r for r in old if r["name"] == name and r["mode"] == mode)
                assert [sha(before), sha(after)] == ref["prg_sha256"] and [left, right] == ref["cycles"]
            else:
                assert not any(diff), (name, mode, diff)
            rows.append(dict(name=name, mode=mode, cases=cases, stops=stops, scratch_differences=diff,
                             cycles=[left, right], slower=slower, peak=peak, calls=calls, events=events,
                             prg_bytes=[before.stat().st_size, after.stat().st_size],
                             prg_sha256=[sha(before), sha(after)]))
    print(json.dumps(rows, indent=2))


if __name__ == "__main__":
    main()
