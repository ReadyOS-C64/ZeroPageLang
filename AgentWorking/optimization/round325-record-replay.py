"""Replay the saved record initializer comparison with the sibling application harness."""

import argparse
from collections import Counter
import shutil
from pathlib import Path
import subprocess
import sys
import json
import ctypes as c
import hashlib
import os

parser = argparse.ArgumentParser(description=__doc__)
for option in ("before", "after", "output"):
    parser.add_argument("--" + option, type=Path, required=True)
parser.add_argument(
    "--application", type=Path, default=Path("../sidetris-compiler-comparison")
)
args = parser.parse_args()
W = args.output.resolve()
W.mkdir(parents=True, exist_ok=True)
S = args.application.resolve()
sys.path[:0] = [str(S / "scripts"), str(S / "tests")]
import native, check

sha = lambda p: hashlib.sha256(p.read_bytes()).hexdigest()
tool = Path("../zeropage-tooling/bin/64tass")
tass = os.environ.get("ZEROPAGE_64TASS") or (
    str(tool.resolve()) if tool.is_file() else "64tass"
)


def simulate(img, seed):
    b = img.names["start_init"]
    e = img.names["after_init"]
    addr = img.names["main_state"]
    assert img.names["main_game"] - addr == 254
    # Execute actual code at its linked address, recording the exit state, then RTS.
    raw = bytearray(img.raw)
    raw[e - img.load + 2] = 0x60
    raw[addr - img.load + 2 : addr - img.load + 256] = bytes(
        (i * seed + seed + 17) % 256 for i in range(254)
    )
    before = bytes(raw)
    traces = []

    @native.HOOK
    def hook(pc, a, x, y, p, sp, inst, cycles, memory):
        traces.append((a, x, y, p, sp, cycles, bytes(memory[:65536])))
        return 0

    pcs = (c.c_uint16 * 2)(b, e)
    memory = (c.c_uint8 * 65536)()
    stats = (c.c_uint64 * 6)()
    status = native.CPU.odin64_run_hooks(
        before, len(before), b, 50000, memory, stats, pcs, 2, hook
    )
    assert status == 0 and len(traces) == 2, (status, stats[:])
    a, z = traces
    assert z[-1] == a[-1][:addr] + bytes(254) + a[-1][addr + 254 :]
    return list(z[:5]), z[5] - a[5]


result = []
for name in ("matched-tuned", "matched", "round2"):
    folder = W / name
    src = S / "zeropage" / name / "sidetris.zp64"
    folder.mkdir(exist_ok=True)
    for phase in ("before", "after"):
        subprocess.run(
            [
                getattr(args, phase).resolve(),
                "compile",
                src,
                "-o",
                folder / (phase + ".prg"),
            ],
            env=dict(os.environ, ZEROPAGE_64TASS=tass),
            check=True,
            capture_output=True,
        )
    record = dict(name=name, source_sha256=sha(src), images=[])
    if name == "round2":
        assert (folder / "before.prg").read_bytes() == (
            folder / "after.prg"
        ).read_bytes()
        record["fallback_sha256"] = sha(folder / "before.prg")
        result.append(record)
        continue
    for phase in ("before", "after"):
        raw = folder / (phase + ".prg")
        asm = Path(str(raw) + ".asm").read_text()
        root = folder / phase
        out = root / "zeropage/round2"
        out.mkdir(parents=True, exist_ok=True)
        beg = asm.index(
            "    lda #0\n    "
            + ("sta main_state_mode" if phase == "before" else "ldx #")
        )
        end = asm.index("    ldx #>main_state+0", beg)
        assert (
            phase == "before"
            and asm[beg:end].count("sta ") + asm[beg:end].count("stx ") == 254
        ) or (phase == "after" and "zeropage_record_clear_loop:" in asm[beg:end])
        path = out / "sidetris.asm"
        path.write_text(
            asm[:beg] + "start_init:\n" + asm[beg:end] + "after_init:\n" + asm[end:]
        )
        subprocess.run(
            [
                tass,
                "--m65xx",
                "-q",
                "--cbm-prg",
                "--vice-labels",
                "-l",
                out / "sidetris.prg.labels",
                "-o",
                out / "sidetris.prg",
                path,
            ],
            check=True,
        )
        native.ROOT = root
        img = native.Image("zeropage", "round2")
        assert img.raw == raw.read_bytes()
        states = [simulate(img, i) for i in range(256)]
        if phase == "before":
            baseline = states
        assert [x[0] for x in states] == [x[0] for x in baseline]
        assert len(set(x[1] for x in states)) == 1
        tests = check.test(img)
        assert tests == 1740
        row = dict(
            phase=phase,
            sha256=sha(raw),
            prg_bytes=len(img.raw),
            init_bytes=img.names["after_init"] - img.names["start_init"],
            init_cycles=states[0][1],
            memory_patterns=len(states),
            game_assertions=tests,
        )
        record["images"].append(row)
        print(name, row, flush=True)
    result.append(record)
(W / "app.json").write_text(json.dumps(result, indent=2) + "\n")

import measure

w = W
for phase in ("before", "after"):
    root = w / "metrics" / phase
    (root / "evidence").mkdir(parents=True, exist_ok=True)
    for name in ("matched", "matched-tuned"):
        folder = root / "zeropage" / name
        folder.mkdir(parents=True, exist_ok=True)
        for ext in ("", ".asm", ".labels", ".zpmap.json"):
            shutil.copyfile(
                w / name / (phase + ".prg" + ext), folder / ("sidetris.prg" + ext)
            )
    native.ROOT = measure.ROOT = root
    sys.argv = ["measure", "zeropage/matched", "zeropage/matched-tuned"]
    measure.main()

# Count exact linked game-pointer copies inside the same timed intervals.
native.ROOT = w / "metrics/after"
res = []
for name in ("matched", "matched-tuned"):
    img = native.Image("zeropage", name)
    mmap = json.load(open(img.folder / "sidetris.prg.zpmap.json"))
    sites = {}
    for section in mmap["sections"]:
        if section["kind"] != "code" or not section.get("start"):
            continue
        for pc in range(section["start"], section["end"] - 9):
            i = pc - img.load + 2
            code = img.raw[i : i + 10]
            if (
                code[0] != 0xAD
                or code[3:6] != b"\x85\xfb\xad"
                or code[8:10] != b"\x85\xfc"
            ):
                continue
            src = int.from_bytes(code[1:3], "little")
            if src + 1 != int.from_bytes(code[6:8], "little"):
                continue
            sym = next(
                (k for k, v in img.names.items() if v == src and k.endswith("_game")),
                None,
            )
            if sym:
                sites[pc] = (sym, section["owner"])
    actions = []
    original = native.CPU.odin64_run_hooks

    def track(raw, size, base, limit, mem, stats, pcs, n, callback):
        c = native.c
        keys = list(pcs)[:n] + list(sites) + [img.proc("put")]
        arr = (c.c_uint16 * len(keys))(*keys)
        counts = Counter()
        active = False

        @native.HOOK
        def hook(pc, a, x, y, p, sp, inst, clk, memory):
            nonlocal active
            if pc == keys[1]:
                active = False
            if pc == keys[0]:
                active = True
            if active:
                if pc in sites:
                    counts[sites[pc][0]] += 1
                if pc == keys[-1]:
                    counts["put"] += 1
            return callback(pc, a, x, y, p, sp, inst, clk, memory)

        rc = original(raw, size, base, limit, mem, stats, arr, len(keys), hook)
        calls = counts.pop("put", 0)
        actions.append(
            dict(
                put_calls=calls,
                pointer_publications=sum(counts.values()),
                publication_cycles=14 * sum(counts.values()),
                by_pointer=dict(counts),
            )
        )
        return rc

    native.CPU.odin64_run_hooks = track
    for proc, values, board, prep in [
        ("drop", {"py": 4}, None, ()),
        (
            "clear_columns",
            {},
            [int(x in (0, 1, 18, 19)) for y in range(10) for x in range(20)],
            (),
        ),
        ("rotate", {"kind": 4, "py": 8}, None, ()),
        ("interval", {}, None, ()),
        ("layout", {}, None, ()),
        ("move_update", {}, None, ("layout",)),
    ]:
        r = img.run(proc, values, board, prep, profile=True)
        actions[-1].update(operation=proc, body=r["body"])
        print(
            name,
            proc,
            r["body"]["cycles"],
            actions[-1]["put_calls"],
            actions[-1]["pointer_publications"],
            actions[-1]["publication_cycles"],
        )
    native.CPU.odin64_run_hooks = original
    res.append(dict(name=name, prg_sha256=img.hash, sites=len(sites), actions=actions))
(w / "hot.json").write_text(json.dumps(res, indent=2))
