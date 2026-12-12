"""Measure the potential saving from two private frame-link writes on R310."""
import argparse
import json
import subprocess
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parents[1] / "scripts"))
from call_calibration_measure import labels, make_machine, run_workload
from run_call_calibration import command_tool, sha
from run_word_context_calibration import PARAMS, cases, expected_calls, oracle, verify_native_calls


def probe(lib, machine, row, out):
    name = row["workload"]
    before = Path(row["artifact"])
    old = row["measurement"]
    assert sha(before) == old["prg_sha256"]
    packet = "    lda #$00\n    sta $c808\n    lda #$c8\n    sta $c809\n"
    text = Path(str(before) + ".asm").read_text()
    assert text.count(packet) == 1
    path = out / f"{name}.prg"
    asm = Path(str(path) + ".asm")
    asm.write_text(text.replace(packet, ""))
    subprocess.run([command_tool("ZEROPAGE_64TASS", "64tass", "64tass"), "--m65xx", "--cbm-prg",
                    "-q", "--vice-labels", "-l", str(path) + ".labels", "-o", path, asm], check=True)
    # The removed bytes precede later symbols. Check their actual relocations
    # by running the assembled trial and inspecting the real calls.
    # Supply only the section metadata used by the calibration runner.
    cut = labels(Path(str(before) + ".labels"))["workload_adjust"]
    metadata = json.loads(Path(str(before) + ".zpmap.json").read_text())
    for section in metadata["sections"]:
        if section["start"] is None or section["end"] <= cut:
            continue
        if section["start"] > cut:
            assert section["start"] >= cut + 10
            section["start"] -= 10
        section["end"] -= 10
        section["size"] = section["end"] - section["start"]
    Path(str(path) + ".zpmap.json").write_text(json.dumps({"sections": metadata["sections"],
                                                           "zero_page": metadata.get("zero_page")}))
    trial = dict(row, artifact=str(path), files={"workload.prg": sha(path)})
    result = run_workload(lib, machine, trial, case_source=cases, required_inputs=lambda w, case: (0, 1, 2))
    native = verify_native_calls(lib, trial, "stack", helper_params=PARAMS,
                                 oracle_fn=oracle, expected_calls_fn=expected_calls)
    for left, right in zip(row["native_calls"], native, strict=True):
        for a, b in zip(left["entries"], right["entries"], strict=True):
            for key in ("frame", "params", "helper"):
                assert a[key] == (list(b[key]) if key == "params" else b[key]), (a, b)
    for case, a, b in zip(cases(name), old["cases_detail"], result["cases_detail"], strict=True):
        assert case.name == a["name"] == b["name"]
        assert a["cycles"] - b["cycles"] == 12 * case.count
    return dict(name=name, cases=result["cases"], iterations=sum(c.count for c in cases(name)),
                cycles=[r["metrics"]["cycles"] for r in (old, result)],
                bytes=[r["footprint"]["prg_bytes"] for r in (old, result)],
                prg_sha256=[sha(before), sha(path)],
                high_water=[r["footprint"]["software_stack_written_high_water"] for r in (old, result)],
                writes=[r["footprint"]["software_stack_timed_write_ranges"] for r in (old, result)])


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("measurements", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument("--library", type=Path, required=True)
    args = parser.parse_args()
    out = args.output.resolve()
    out.mkdir(parents=True, exist_ok=True)
    lib, machine = make_machine(args.library.resolve())
    try:
        rows = json.loads(args.measurements.read_text())["rows"]
        print(json.dumps([probe(lib, machine, row, out) for row in rows if row["software_stack"]], indent=2))
    finally:
        lib.calibration_destroy(machine)
