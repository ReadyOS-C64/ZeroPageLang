"""Measure matched static/stack expression chains with the existing leaf oracle.

This separate source profile exposes literal staging after a nontrivial LHS.
It does not replace or redefine the original branch/leaf/nested benchmarks.
"""
import argparse
import json
import os
from pathlib import Path
import shutil
import sys

from run_call_calibration import ROOT, command_tool, run, sha


def main():
    if not __debug__:
        raise SystemExit("Native calibration verification requires assertions; do not use Python -O.")
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, default=ROOT / "build/expression-calibration")
    parser.add_argument("--compiler", type=Path, default=Path(os.environ.get("ZEROPAGE_TEST_COMPILER", ROOT / "zig-out/bin/zp64c")))
    parser.add_argument("--library", type=Path, default=Path(os.environ["ZEROPAGE_CALIBRATION_LIBRARY"]) if os.environ.get("ZEROPAGE_CALIBRATION_LIBRARY") else None)
    args = parser.parse_args()
    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=True)
    compiler = output / "zp64c-frozen"
    if compiler.exists():
        if sha(compiler) != sha(args.compiler):
            raise RuntimeError("output belongs to a different compiler; use another directory")
    else:
        shutil.copy2(args.compiler.resolve(), compiler)
    env = dict(os.environ, ZEROPAGE_64TASS=str(command_tool("ZEROPAGE_64TASS", "64tass", "64tass")))
    library = args.library.resolve() if args.library else output / "calibration-peddle.dylib"
    if not library.exists():
        cxx = command_tool("CXX", "clang++", "clang++")
        if sys.platform == "darwin" and "DEVELOPER_DIR" not in env and Path("/Library/Developer/CommandLineTools").exists():
            env["DEVELOPER_DIR"] = "/Library/Developer/CommandLineTools"
        command = [cxx, "-std=c++20", "-O2", "-dynamiclib" if sys.platform == "darwin" else "-shared", "-fPIC", "-I" + str(ROOT / "third_party/peddle"), ROOT / "tests/perf/call_calibration_peddle.cpp", *sorted((ROOT / "third_party/peddle/Peddle").glob("*.cpp")), "-o", library]
        run(command, ROOT, output / "peddle-build.log", env)
    rows = []
    for variant in ("static", "stack"):
        source = ROOT / f"examples/benchmarks/calls/expression_{variant}.zp64"
        folder = output / variant
        folder.mkdir(exist_ok=True)
        artifact = folder / "workload.prg"
        command = [compiler, "compile", source, "-o", artifact]
        run(command, folder, folder / "compile.log", env)
        rows.append(dict(compiler="zeropage-expression-" + variant, compiler_sha256=sha(compiler),
                         workload="leaf", source_profile="expression-chain", source=str(source),
                         source_sha256=sha(source), command=list(map(str, command)), artifact=str(artifact),
                         software_stack=dict(base=0xC800, capacity=256, zp_sp=0xF7, zp_fp=0xF9) if variant == "stack" else None,
                         files={"workload.prg": sha(artifact)}))
    manifest = output / "expression-builds.json"
    manifest.write_text(json.dumps(rows, indent=2) + "\n")
    run([sys.executable, ROOT / "scripts/call_calibration_measure.py", manifest, output / "expression-measurements.json", "--library", library], ROOT, output / "measure.log", env)
    data = json.loads((output / "expression-measurements.json").read_text())
    assert data["status"] == "green" and len(data["rows"]) == 2 and sum(row["cases"] for row in data["rows"]) == 450
    print("verified 450 expression-chain calls across matched static/stack images")


if __name__ == "__main__":
    main()
