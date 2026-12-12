"""Compile and measure matched runtime-input calling examples on pinned tools."""
import argparse

if not __debug__:
    raise SystemExit("Native calibration verification requires assertions; run Python without -O.")
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys

from call_calibration_protocol import WORKLOADS
from prepare_call_calibration import sources

ROOT = Path(__file__).resolve().parents[1]


def sha(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()


def command_tool(env_name, sibling, command):
    value = os.environ.get(env_name)
    if value:
        return Path(value).expanduser().resolve()
    candidate = ROOT.parent / "zeropage-tooling/bin" / sibling
    if candidate.is_file():
        return candidate.resolve()
    found = shutil.which(command)
    if not found:
        raise RuntimeError(f"set {env_name}: {command} was not found")
    return Path(found).resolve()


def run(command, folder, log, env):
    process = subprocess.run([str(v) for v in command], cwd=folder, env=env, capture_output=True, text=True)
    log.write_text(process.stdout + process.stderr)
    if process.returncode:
        raise RuntimeError(f"command failed ({process.returncode}); see {log}")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, default=ROOT / "build/call-calibration")
    parser.add_argument("--compiler", type=Path, default=Path(os.environ.get("ZEROPAGE_TEST_COMPILER", ROOT / "zig-out/bin/zp64c")))
    parser.add_argument("--library", type=Path, default=Path(os.environ["ZEROPAGE_CALIBRATION_LIBRARY"]) if os.environ.get("ZEROPAGE_CALIBRATION_LIBRARY") else None)
    parser.add_argument("--zeropage-only", action="store_true")
    args = parser.parse_args()
    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=True)
    env = dict(os.environ)
    assembler = command_tool("ZEROPAGE_64TASS", "64tass", "64tass")
    env["ZEROPAGE_64TASS"] = str(assembler)
    manifest = []
    for path, text in sources().items():
        actual = ROOT / path
        if actual.read_text() != text:
            raise RuntimeError(f"generated example differs: {path}; inspect before running prepare_call_calibration.py")
        manifest.append(dict(path=path, sha256=sha(actual)))
    (output / "source-manifest.json").write_text(json.dumps(manifest, indent=2) + "\n")
    compiler = output / "zp64c-frozen"
    if compiler.exists():
        if sha(compiler) != sha(args.compiler):
            raise RuntimeError("output belongs to a different compiler; use another output directory")
    else:
        shutil.copy2(args.compiler.resolve(), compiler)
    library = args.library.resolve() if args.library else output / "calibration-peddle.dylib"
    if not library.exists():
        cxx = command_tool("CXX", "clang++", "clang++")
        if sys.platform == "darwin" and "DEVELOPER_DIR" not in env and Path("/Library/Developer/CommandLineTools").exists():
            env["DEVELOPER_DIR"] = "/Library/Developer/CommandLineTools"
        command = [cxx, "-std=c++20", "-O2", "-dynamiclib" if sys.platform == "darwin" else "-shared", "-fPIC", "-I" + str(ROOT / "third_party/peddle"), ROOT / "tests/perf/call_calibration_peddle.cpp", *sorted((ROOT / "third_party/peddle/Peddle").glob("*.cpp")), "-o", library]
        run(command, ROOT, output / "peddle-build.log", env)
    rows = []
    for variant in ("static", "stack"):
        for workload in WORKLOADS:
            source = ROOT / f"examples/benchmarks/calls/{workload}_{variant}.zp64"
            folder = output / "artifacts" / ("zeropage-" + variant) / workload
            folder.mkdir(parents=True, exist_ok=True)
            artifact = folder / "workload.prg"
            command = [compiler, "compile", source, "-o", artifact]
            run(command, folder, folder / "compile.log", env)
            rows.append(dict(compiler="zeropage-" + variant, compiler_sha256=sha(compiler), workload=workload,
                             source=str(source), source_sha256=sha(source), command=list(map(str, command)), artifact=str(artifact),
                             software_stack=dict(base=0xC800, capacity=256, zp_sp=0xF7, zp_fp=0xF9) if variant == "stack" else None,
                             files={"workload.prg": sha(artifact)}))
            print("built", "zeropage-" + variant, workload, artifact.stat().st_size, flush=True)
    internal = output / "zeropage-builds.json"
    internal.write_text(json.dumps(rows, indent=2) + "\n")
    run([sys.executable, ROOT / "scripts/call_calibration_measure.py", internal, output / "zeropage-measurements.json", "--library", library], ROOT, output / "zeropage-measurements.log", env)
    assert json.loads((output / "zeropage-measurements.json").read_text())["status"] == "green"
    (output / "internal-first.json").write_text(json.dumps(dict(compiler_sha256=sha(compiler), builds_sha256=sha(internal),
        measurements_sha256=sha(output / "zeropage-measurements.json"), source_manifest_sha256=sha(output / "source-manifest.json"),
        runner_sha256=sha(library)), indent=2) + "\n")
    if args.zeropage_only:
        print("verified six ZeroPage images before counterpart compilation", flush=True)
        return
    sibling = ROOT.parent / "sidetris-compiler-comparison"
    pins = json.loads((sibling / "TOOLCHAINS.json").read_text())
    oscar = sibling / pins["oscar64"]["executable"]
    prog8 = sibling / pins["prog8"]["jar"]
    assert sha(oscar) == pins["oscar64"]["sha256"] and sha(prog8) == pins["prog8"]["sha256"]
    java = command_tool("ZEROPAGE_JAVA", "java", "java")
    env["PATH"] = str(assembler.parent) + os.pathsep + env["PATH"]
    for profile in ("oscar64-size", "oscar64-speed", "prog8", "prog8-nosysinit"):
        for workload in WORKLOADS:
            folder = output / "artifacts" / profile / workload
            folder.mkdir(parents=True, exist_ok=True)
            artifact = folder / "workload.prg"
            if profile.startswith("oscar64"):
                source = ROOT / f"examples/comparison/calls/{workload}.c"
                exe = oscar
                command = [oscar, "-ii=" + str(sibling / "tools/oscar64/include"), "-n", "-Os" if profile.endswith("size") else "-O3", "-tm=c64", "-tf=prg", "-g", "-o=workload.prg", source]
            else:
                source = ROOT / (f"examples/comparison/calls/no_sysinit/{workload}.p8" if profile.endswith("nosysinit") else f"examples/comparison/calls/{workload}.p8")
                consumed = folder / "workload.p8"
                shutil.copy2(source, consumed)
                exe = prog8
                command = [java, "-jar", prog8, "-target", "c64", "-out", folder, consumed]
            run(command, folder, folder / "compile.log", env)
            rows.append(dict(compiler=profile, compiler_sha256=sha(exe), workload=workload, source=str(source), source_sha256=sha(source),
                             command=list(map(str, command)), artifact=str(artifact), files={"workload.prg": sha(artifact)}))
            print("built", profile, workload, artifact.stat().st_size, flush=True)
    builds = output / "all-builds.json"
    builds.write_text(json.dumps(rows, indent=2) + "\n")
    run([sys.executable, ROOT / "scripts/call_calibration_measure.py", builds, output / "all-measurements.json", "--library", library], ROOT, output / "all-measurements.log", env)
    data = json.loads((output / "all-measurements.json").read_text())
    assert data["status"] == "green" and len(data["rows"]) == 18
    print("verified", sum(row["cases"] for row in data["rows"]), "calls in 18 matched native images", flush=True)


if __name__ == "__main__":
    main()
