"""Rebuild, profile and compare record accesses with the sibling Peddle harness."""

import argparse
from collections import Counter
import shutil
from pathlib import Path
import subprocess
import sys
import json
import random
import hashlib
import os

parser = argparse.ArgumentParser(description=__doc__)
for option in ("before", "after", "output"):
    parser.add_argument("--" + option, type=Path, required=True)
parser.add_argument(
    "--application", type=Path, default=Path("../sidetris-compiler-comparison")
)
args = parser.parse_args()
if not __debug__:
    parser.error("Run with Python assertions enabled")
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
    record = dict(name=name, source_sha256=sha(src))
    if name == "round2":
        assert (folder / "before.prg").read_bytes() == (
            folder / "after.prg"
        ).read_bytes()
        record["fallback_sha256"] = sha(folder / "before.prg")
        result.append(record)
        continue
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
    for name in ("matched", "matched-tuned"):
        image = native.Image("zeropage", name)
        tests = check.test(image)
        assert tests == 1740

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


def alternate(img, proc, target, data, amount, decimal):
    """Call the real body with a second record, preserving the entire main record."""
    c = native.c
    driver = 0x7000
    assert img.end < target - 1 and target + 256 < driver
    addr = img.names[proc + "_game"]
    start = img.names["main_state"]
    assert img.names["main_game"] - start == 254
    little = lambda n: n.to_bytes(2, "little")
    code = bytes([0xF8 if decimal else 0xD8, 0x20]) + little(img.proc(proc)) + b"\x60"
    raw = bytearray(img.raw) + bytes(driver - img.end) + code

    def patch(at, value):
        index = at - img.load + 2
        raw[index : index + len(value)] = value

    patch(addr, little(target))
    patch(target - 1, b"\xa5" + data + b"\x5a\x55\xaa")
    if proc == "addScore":
        patch(img.names["addScore_amount"], little(amount))
    registers = []

    @native.HOOK
    def capture(pc, a, x, y, p, sp, instructions, cycles, memory):
        registers.append((a, x, y, p, sp))
        return 0

    mem = (c.c_uint8 * 65536)()
    stats = (c.c_uint64 * 6)()
    pcs = (c.c_uint16 * 1)(driver + 4)
    rc = native.CPU.odin64_run_hooks(
        bytes(raw), len(raw), driver, 100000, mem, stats, pcs, 1, capture
    )
    assert rc == 0 and len(registers) == 1, (proc, decimal, rc, list(stats))
    mem = bytes(mem)
    assert mem[start : start + 254] == bytes(254)
    assert mem[addr : addr + 2] == little(target)
    assert mem[target - 1] == 0xA5
    assert mem[target + 254 : target + 257] == b"\x5a\x55\xaa"
    if proc == "clearColumns":
        columns = [data[i : i + 10] for i in range(35, 235, 10)]
        kept = [col for col in columns if 0 in col]
        assert registers[0][0] == len(columns) - len(kept)
        expected = bytes(10 * (20 - len(kept))) + b"".join(kept)
        assert mem[target : target + 254] == data[:35] + expected + data[235:]
    # Omit relocated code, inactive hardware stack and driver. Check all
    # zero page, the second record and ordinary RAM outside the two images.
    return registers[0], mem[:256], mem[512:img.load], mem[0x5000:driver], mem[driver + 5 :]


def differential(name):
    images = []
    for phase in ("before", "after"):
        native.ROOT = W / "metrics" / phase
        images.append(native.Image("zeropage", name))
    assert max(img.end for img in images) < 0x5000
    rng = random.Random(326)
    counts = Counter()
    for i in range(256):
        target = 0x6000 + i
        data = bytearray(rng.randbytes(254))
        data[7] = i % 100
        data[8] = i % 255 + 1
        if i % 4 == 0:
            data[35:235] = bytes([i // 4 % 2]) * 200
        elif i % 4 == 1:
            data[35:235] = bytes(
                int(x in (0, 1, 18, 19)) for x in range(20) for _ in range(10)
            )
        else:
            data[35:235] = bytes(rng.randrange(8) for _ in range(200))
        amount = rng.randrange(65536)
        for proc in ("clearColumns", "reset", "addScore", "updateBest", "interval"):
            # Column subtraction requires binary mode to reach zero.
            modes = (False,) if proc == "clearColumns" else (False, True)
            for decimal in modes:
                before, after = [
                    alternate(img, proc, target, data, amount, decimal) for img in images
                ]
                assert before == after, (name, proc, i, decimal)
                counts[proc + ("_decimal" if decimal else "_binary")] += 1
    return dict(name=name, comparisons=sum(counts.values()), cases=counts)


rows = [differential(name) for name in ("matched", "matched-tuned")]
(W / "alternate.json").write_text(json.dumps(rows, indent=2) + "\n")
print(rows)


# Small standalone exercise of the local pass. The first two field
# loads already share a setup in the prior compiler.
source = W / "fields.zp64"
source.write_text(
    """const Board = struct { cells: [3]u8, a: u8, b: u8, c: u8 };
fn sum(p: *Board) u8 { return p.a + p.b + p.c; }
export fn main() void {
    var state = Board{ .cells = [_]u8{1, 2, 3}, .a = 9, .b = 17, .c = 24 };
    const screen: [*]volatile u8 = @ptrFromInt(1024);
    screen[0] = sum(&state);
}
"""
)
fields = {}
for phase in ("before", "after"):
    image = W / (phase + "-fields.prg")
    subprocess.run(
        [getattr(args, phase).resolve(), "compile", source, "-o", image],
        env=dict(os.environ, ZEROPAGE_64TASS=tass),
        capture_output=True,
        check=True,
    )
    raw = image.read_bytes()
    c = native.c
    mem = (c.c_uint8 * 65536)()
    stats = (c.c_uint64 * 6)()
    entry = native.labels(Path(str(image) + ".labels"))["main"]
    rc = native.CPU.odin64_run(raw, len(raw), entry, 10000, mem, stats)
    assert rc == 0 and mem[1024] == 50
    fields[phase] = dict(
        prg_bytes=len(raw), instructions=stats[0], cycles=stats[1], result=mem[1024]
    )
assert fields["before"]["prg_bytes"] - fields["after"]["prg_bytes"] == 10
assert fields["before"]["cycles"] - fields["after"]["cycles"] == 14
(W / "fields.json").write_text(json.dumps(fields, indent=2) + "\n")
