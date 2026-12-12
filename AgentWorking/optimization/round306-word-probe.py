"""Price private Y reuse and dead Y restoration in paired word benchmarks."""

import argparse
import json
import os
import subprocess
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(ROOT / "scripts"))
from call_calibration_measure import labels, make_machine, run_workload
from run_call_calibration import command_tool, sha
from run_word_context_calibration import (
    PARAMS,
    cases,
    expected_calls,
    oracle,
    verify_native_calls,
)


def trial(text, variant, work):
    if variant == "stack":
        # Test whether overwrites in callers make these Y loads redundant.
        # Preserve the separate Y restoration at the bottom of the loop.
        assert text.count("    ldy #$04\n    pla\n") == 1
        assert text.count("    ldy #$c8\n    lda workload_run_i\n") == 1
        return text.replace("    ldy #$04\n    pla\n", "    pla\n").replace(
            "    ldy #$c8\n    lda workload_run_i\n", "    lda workload_run_i\n"
        )
    # Only replace single-level arithmetic spills. Leave nested
    # saves, flags and the existing expression scratch publication alone.
    for src in ["workload_adjust_input"] + (["workload_mix_input"] if work == "word_sum" else []):
        seq = f"    pha\n    txa\n    adc {src}+1\n    tax\n    pla\n"
        assert text.count(seq) == 1
        text = text.replace(seq, seq.replace(" pha", " tay").replace(" pla", " tya"))
    return text


def main():
    if not __debug__:
        raise RuntimeError("requires Python assertions")
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("output", type=Path)
    ap.add_argument("--library", type=Path, required=True)
    ap.add_argument("--compiler", type=Path, default=ROOT / "zig-out/bin/zp64c")
    args = ap.parse_args()
    tass = command_tool("ZEROPAGE_64TASS", "64tass", "64tass")
    rows = []
    lib, machine = make_machine(args.library.resolve())
    try:
        for prior in json.loads((HERE / "round305-screen-page.json").read_text())["rows"][6:10]:
            work = prior["workload"]
            variant = prior["compiler"].split("-")[-1]
            src = ROOT / prior["source"]
            assert sha(src) == prior["source_sha256"]
            folder = args.output.resolve() / (work + "-" + variant)
            folder.mkdir(parents=True, exist_ok=True)
            old = folder / "before.prg"
            image = folder / "trial.prg"
            subprocess.run(
                [args.compiler.resolve(), "compile", src, "-o", old],
                env=dict(os.environ, ZEROPAGE_64TASS=str(tass)),
                capture_output=True,
                check=True,
            )
            assert sha(old) == prior["prg_sha256"][1]
            asm = Path(str(image) + ".asm")
            asm.write_text(trial(Path(str(old) + ".asm").read_text(), variant, work))
            lab = Path(str(image) + ".labels")
            subprocess.run(
                [
                    tass,
                    "--m65xx",
                    "--cbm-prg",
                    "-q",
                    "--vice-labels",
                    "--labels=" + str(lab),
                    "-o",
                    image,
                    asm,
                ],
                check=True,
            )
            # run_workload consumes working sections. Bind each to its
            # actual address in the trial, without copying old code spans.
            metadata = json.loads(Path(str(old) + ".zpmap.json").read_text())
            symbols = labels(lab)
            sections = []
            for s in metadata["sections"]:
                if s["kind"] == "code" or not s["size"]:
                    continue
                s["start"] = symbols[s["labels"][0]]
                s["end"] = s["start"] + s["size"]
                sections.append(s)
            Path(str(image) + ".zpmap.json").write_text(json.dumps({"sections": sections}))
            profiles = []
            for path in (old, image):
                row = {
                    "compiler": prior["compiler"],
                    "workload": work,
                    "artifact": str(path),
                    "files": {"workload.prg": sha(path)},
                    "software_stack": {"base": 0xC800, "capacity": 256, "zp_sp": 0xF7, "zp_fp": 0xF9}
                    if variant == "stack"
                    else None,
                }
                result = run_workload(
                    lib, machine, row, case_source=cases, required_inputs=lambda w, c: (0, 1, 2)
                )
                checks = verify_native_calls(
                    lib,
                    row,
                    variant,
                    helper_params=PARAMS,
                    oracle_fn=oracle,
                    expected_calls_fn=expected_calls,
                )
                assert len(checks) == 4
                profiles.append(result)
            cycles = [p["metrics"]["cycles"] for p in profiles]
            assert cycles[0] == prior["cycles"][1]
            deltas = [
                r["cycles"] - l["cycles"]
                for l, r in zip(*(p["cases_detail"] for p in profiles), strict=True)
            ]
            assert max(deltas) <= 0 and len(deltas) == 224
            rows.append(
                {
                    "workload": work,
                    "variant": variant,
                    "cases": len(deltas),
                    "faster": sum(d < 0 for d in deltas),
                    "slower": 0,
                    "cycles": cycles,
                    "prg_bytes": [p.stat().st_size for p in (old, image)],
                    "prg_sha256": [sha(old), sha(image)],
                }
            )
    finally:
        lib.calibration_destroy(machine)
    print(json.dumps(rows, indent=2))


if __name__ == "__main__":
    main()
