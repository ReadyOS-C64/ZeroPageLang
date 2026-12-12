"""Measure removing a taken jump, dead fill and overflow stub after a known passing guard."""
import argparse
import json
import os
from pathlib import Path
import re
import subprocess
import sys

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parents[1] / "scripts"))
from call_calibration_measure import labels, make_machine, run_workload
from run_call_calibration import command_tool, sha
import byte_call_protocol
import parameter_alias_protocol
import verify_static_calls


def trial(lib, machine, output, row, protocol, compact):
    before = Path(row["image"])
    assert sha(before) == row["prg_sha256"]
    asm = Path(str(before) + ".asm").read_text()
    old = labels(Path(str(before) + ".labels"))
    guard = "zeropage_stack_guard_0"
    assert asm.count(guard + "_overflow") == 1
    jump = "    jmp " + guard + "_ok\n    .fill 10,0\n" + guard + "_overflow:\n    jmp zeropage_stack_overflow_trap\n"
    divide = row["workload"] == "divide"
    reduction = 18 if divide else 16
    if divide:
        jump = jump.replace("10,0", "12,0")
    assert asm.count(jump) == 1
    cut = old[guard + "_ok"]
    pad = re.search(r"; call input loop layout padding bytes=(\d+)\n    .fill \1,0\n", asm)
    assert pad or (divide and not compact)
    asm = asm.replace(jump, "")
    extra = int(pad[1]) if compact else 0
    if compact:
        asm = asm.replace(pad[0], "")
    path = output / (row["workload"] + ("-compact" if compact else "-jump") + ".prg")
    source = Path(str(path) + ".asm")
    source.write_text(asm)
    subprocess.run([command_tool("ZEROPAGE_64TASS", "64tass", "64tass"), "--m65xx", "--cbm-prg",
                    "-q", "--vice-labels", "-l", str(path) + ".labels", "-o", path, source], check=True)
    new = labels(Path(str(path) + ".labels"))
    assert old[guard + "_ok"] - new[guard + "_ok"] == reduction
    assert before.stat().st_size - path.stat().st_size == reduction + extra
    metadata = json.loads(Path(str(before) + ".zpmap.json").read_text())
    working = []
    for section in metadata["sections"]:
        if section["kind"] not in ("static_frame", "scratch", "data", "bss", "return_slot"):
            continue
        if section["start"] is not None and section["start"] >= cut:
            delta = reduction + (extra if extra and section["start"] >= old["workload_run"] else 0)
            section["start"] -= delta
            section["end"] -= delta
        working.append(section)
    Path(str(path) + ".zpmap.json").write_text(json.dumps(dict(sections=working)))
    request = dict(compiler=row["compiler"], workload=row["workload"], artifact=str(path),
                   files={"workload.prg": sha(path)}, software_stack=row["footprint"]["software_stack"])
    result = run_workload(lib, machine, request, case_source=protocol.cases,
                          required_inputs=(lambda w, c: range(4)) if divide else protocol.required_input_offsets)
    deltas = [b["cycles"] - a["cycles"] for a, b in zip(row["cases_detail"], result["cases_detail"], strict=True)]
    return dict(workload=row["workload"], removed_padding=extra, cases=len(deltas),
                improved=sum(d < 0 for d in deltas), slower=sum(d > 0 for d in deltas),
                cycles=[m["metrics"]["cycles"] for m in (row, result)],
                prg_bytes=[m["footprint"]["prg_bytes"] for m in (row, result)],
                images=[sha(before), sha(path)])


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--library", type=Path, required=True)
    parser.add_argument("--xor", type=Path, required=True)
    parser.add_argument("--byte", type=Path, required=True)
    parser.add_argument("--compiler", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    out = args.output.resolve()
    out.mkdir(parents=True, exist_ok=True)
    lib, machine = make_machine(args.library.resolve())
    try:
        rows = []
        for protocol, path, name in [(parameter_alias_protocol, args.xor, "xor"),
                                     (byte_call_protocol, args.byte, "byte_nested")]:
            item, = [row for row in json.loads(path.read_text())["rows"]
                     if row["workload"] == name and row["compiler"].endswith("-stack")]
            for compact in (False, True):
                rows.append(trial(lib, machine, out, item, protocol, compact))
        image = out / "divide-stack.prg"
        env = dict(os.environ, ZEROPAGE_64TASS=str(command_tool("ZEROPAGE_64TASS", "64tass", "64tass")))
        subprocess.run([args.compiler.resolve(), "compile", verify_static_calls.source("divide", "stack"),
                        "-o", image], check=True, capture_output=True, env=env)
        request = dict(compiler="zeropage-divide-stack", workload="divide", artifact=str(image),
                       files={"workload.prg": sha(image)},
                       software_stack=dict(base=0xc8f9, capacity=256, zp_sp=0xe0, zp_fp=0xe2))
        item = run_workload(lib, machine, request, case_source=verify_static_calls.cases,
                            required_inputs=lambda w, c: range(4))
        rows.append(trial(lib, machine, out, item, verify_static_calls, False))
        print(json.dumps(rows, indent=2))
    finally:
        lib.calibration_destroy(machine)
