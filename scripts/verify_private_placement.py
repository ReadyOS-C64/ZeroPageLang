"""Replay R306 against R305 with physical call, data and display checks."""

import argparse
import json
import os
import subprocess
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

from call_calibration_measure import labels
from run_call_calibration import ROOT, command_tool, sha
from verify_binary_stride import HISTORY, MODES, ORIGIN, read


def checker_source():
    base = HISTORY / "round279-native.cpp"
    assert sha(base) == "0ab458dad5cfa9e1a2ba3c4f66d4f62421f3363321934b857d2ed20c0efa7696"
    src = base.read_text()
    first = src.index(" std::array<std::pair<unsigned,unsigned>,12> eliminated;")
    end = src.index(" Machine a,b;", first)
    src = src[:first] + src[end:]
    first = src.index("   if(a.reg.pc==start)")
    end = src.index("   if(!equal()||a.memory", first)
    src = src[:first] + src[end:]
    # R305's two private inlined predicate boundaries on each path.
    src = src.replace(
        "a.reg.pc==p.inlineEnd[0]",
        "a.reg.pc==p.inlineEnd[0]||a.reg.pc==0x90b||a.reg.pc==0x90e||a.reg.pc==0x950||(a.reg.pc==0x910&&!a.reg.y)",
    )
    src = src.replace(
        "   ++steps;",
        """
   if (a.pc==0x946) ++binaryInlines;
   if (a.pc==0x905 && a.reg.pc==0x907) ++removedPayload;
   if (a.pc>=0x900 && a.pc<0x959 && a.op==0x91) {
       if(a.io.size()!=1 || a.writes.size()!=1 || a.writes[0].at!=a.io[0].at) return report(__LINE__);
       ++coldInlines;
   }
   ++steps;""",
    )
    # Dispatch separate direct predicate tests only on images that
    # retain the standalone entry. Keep the ordinary grid unmodified.
    direct = next(line for line in src.splitlines() if "if(!check(3," in line)
    src = src.replace(direct, "").replace(
        '}else if(mode=="kernels"){',
        '}else if(mode=="predicate"){\n' + direct + '\n }else if(mode=="kernels"){',
    )
    src = src.replace("scheduled_calls", "binary_cells").replace(
        "removed_binary_payload_writes", "page_crossings"
    )
    src = src.replace("decimal_real_calls", "display_reads")
    src = src.replace("return a.reg.pc==b.reg.pc;", "return equal();")
    src = src.replace("if(at>=0xd000)io.push_back", "if(at>=0xd000||(at>=0x400&&at<0x800))io.push_back")
    # Direct calls to render exercise all display paths, including
    # game states that may be rare in the keyboard replay.
    src = src.replace(
        '}else if(mode=="cell"){',
        r"""
 }else if(mode=="prefix"){
  p.roles[0]=25;
  for(unsigned value=0;value<256;++value)for(unsigned bits=0;bits<64;++bits)
   for(unsigned sp:sps)if(!check(0,{value},status(bits),sp,false,{}))return 5;
 }else if(mode=="display"){
  p.roles[0]=28;
  for(unsigned mode=0;mode<2;++mode)for(unsigned outcome=0;outcome<5;++outcome)
   for(unsigned turn:{1u,2u})for(unsigned message=0;message<2;++message)
    for(unsigned bits=0;bits<64;++bits)if(!(bits&8))for(unsigned sp:sps)for(unsigned cursor:{0u,8u}){
     for(unsigned i=0;i<9;++i)board[i]=(i+turn+bits)%3;
     if(!check(0,{0x4000,cursor,mode,outcome,turn,message},status(bits),sp,false,{}))return 5;
    }
 }else if(mode=="cell"){""",
    )
    return src


def checker(out, src=None):
    if src is None:
        src = checker_source()
    cpp = out / "check.cpp"
    cpp.write_text(src)
    engine = out / "check"
    peddle = ROOT / "third_party/peddle"
    subprocess.run(
        [
            os.environ.get("CXX", "c++"),
            "-std=c++20",
            "-O2",
            "-I",
            peddle,
            "-I",
            peddle / "Peddle",
            cpp,
            *sorted((peddle / "Peddle").glob("*.cpp")),
            "-o",
            engine,
        ],
        check=True,
    )
    return engine


def bind(name, before, after, plan, prior):
    source = next(r for r in prior["native"]["bindings"] if r["name"] == name)
    assert sha(ROOT / source["source"]) == source["source_sha256"]
    assert sha(before) == source["prg_sha256"][1]
    layout = HISTORY / f"round305-{name}.layout"
    lines = layout.read_text().splitlines()
    n = int(lines[0])
    old, new = [labels(Path(str(p) + ".labels")) for p in (before, after)]
    expected = next(r for r in prior["experimental_size"] if r["name"] == name and r["mode"] == "packed")
    assert [sha(before), sha(after)] == expected["prg_sha256"]
    assert sha(layout) == source["layout_sha256"]
    names = sorted((k for k, pad in expected["order"]), key=old.get)
    assert sorted(names, key=new.get) == [k for k, pad in expected["order"]]
    assert old["glyphFilled_cell"] - old["glyphFilled"] == 201

    def move(pc):
        if pc < old["glyphFilled"]:
            return pc
        if pc < old["glyphFilled_cell"]:
            return 65536
        k = max((k for k in ["glyphFilled_cell", *names] if old[k] <= pc), key=old.get)
        return pc - old[k] + new[k]

    assert {k: move(pc) for k, pc in old.items() if move(pc) != 65536} == new
    offset = ORIGIN - 2
    left, right = [bytes(offset) + path.read_bytes() for path in (before, after)]
    assert len(left) - len(right) == 201
    instructions = []
    for row in lines[1 : n + 1]:
        addr, owner, widths = row.split()
        pc = int(addr)
        for w in map(int, widths):
            if not 0x900 <= pc < 0x964:
                instructions.append((pc, w, int(owner)))
            pc += w
    # Decode the R305 binary schedule in the aligned gap.
    widths = {
        0xB9: 3,
        0x65: 2,
        0x90: 2,
        0xE8: 1,
        0x8C: 3,
        0x4E: 3,
        0x6E: 3,
        0x85: 2,
        0x86: 2,
        0xA0: 2,
        0x8A: 1,
        0xB0: 2,
        0x69: 2,
        0xA9: 2,
        0x91: 2,
        0x18: 1,
        0x4C: 3,
        0xAD: 3,
        0xAC: 3,
        0xC8: 1,
        0xC0: 2,
        0xE9: 2,
        0xAA: 1,
    }
    pc = 0x900
    while left[pc]:
        width = widths[left[pc]]
        instructions.append((pc, width, 23))
        pc += width
    assert pc == 0x959 and not any(left[pc:0x964])
    # Reconstruct every byte, including unlabelled padding and the
    # complete physical address of each surviving absolute instruction.
    rebuilt = bytearray(left[:ORIGIN])
    relocated = []
    patches = {}
    for pc, w, owner in instructions:
        if move(pc) == 65536:
            continue
        if w == 3:
            base = int.from_bytes(left[pc + 1 : pc + 3], "little")
            assert move(base) != 65536
            if base < len(left) and base != move(base):
                patches[pc + 1], patches[pc + 2] = move(base).to_bytes(2, "little")
                relocated.append(pc)
        elif left[pc] & 31 == 16:
            assert w == 2
            dest = pc + 2 + int.from_bytes(left[pc + 1 : pc + 2], "little", signed=True)
            assert move(dest) - move(pc) == dest - pc
            assert (pc + 2) >> 8 != dest >> 8 or (move(pc) + 2) >> 8 == move(dest) >> 8
    for pc in sorted(range(ORIGIN, len(left)), key=move):
        if move(pc) != 65536:
            assert move(pc) == len(rebuilt)
            rebuilt.append(patches.get(pc, left[pc]))
    assert rebuilt == right

    def generate(dest, relocate):
        code = [f"{pc} {pc} {relocate(pc)} {w} {owner}" for pc, w, owner in instructions]
        fields = [str(len(code)), *code]
        rows = iter(lines[n + 1 :])

        def pair():
            addr, alias, *rest = map(int, next(rows).split())
            assert addr == alias
            newpc = relocate(addr)
            fields.append(" ".join(map(str, [addr, 0 if newpc == 65536 else newpc, *rest])))
            return rest

        def count():
            value = next(rows)
            fields.append(value)
            return int(value)

        for _ in range(count()):
            pair()
        for _ in range(count()):
            _result, params = pair()
            for j in range(params):
                pair()
        fields.append(next(rows))
        pair()
        pair()
        assert count() == 0 and not list(rows)
        dest.write_text("\n".join(fields) + "\n")

    generate(plan, move)
    generate(plan.with_suffix(".reference"), lambda pc: pc)
    faults = [0x907, 0x911, 0x913, 0x91C, 0x92C, 0x941]
    for target in ["render", "drawBoard", "drawCell"]:
        hits = [
            pc
            for pc in relocated
            if left[pc] == 0x20 and int.from_bytes(left[pc + 1 : pc + 3], "little") == old[target]
        ]
        assert hits, target
        faults.append(move(hits[0]) + 1)
    return {
        "name": name,
        "source": source["source"],
        "source_sha256": source["source_sha256"],
        "prg_sha256": [sha(before), sha(after)],
        "mutations": faults,
        "relocations": len(relocated),
        "layout_sha256": sha(layout),
        "plan_sha256": sha(plan),
    }


def exported(out, source, name, compilers):
    # Root the actual source predicate through the public interface.
    # Check the full input domain including all unsupported enum tags.
    text = (ROOT / source).read_text()
    assert text.count("fn glyphFilled(") == 1
    path = out / f"{name}-export.zp64"
    path.write_text(text.replace("fn glyphFilled(", "export fn glyphFilled("))
    images = []
    for phase, compiler in enumerate(compilers):
        image = out / f"{name}-export-{phase}.prg"
        env = dict(os.environ, ZEROPAGE_64TASS=str(command_tool("ZEROPAGE_64TASS", "64tass", "64tass")))
        subprocess.run(
            [compiler.resolve(), "compile", path, "-o", image], env=env, check=True, capture_output=True
        )
        images.append(image)
    for suffix in ("", ".labels", ".asm"):
        assert Path(str(images[0]) + suffix).read_bytes() == Path(str(images[1]) + suffix).read_bytes()
    sym = labels(Path(str(images[0]) + ".labels"))
    image = bytes(ORIGIN - 2) + images[0].read_bytes()
    code = []
    pc = sym["glyphFilled"]
    while pc < sym["glyphFilled_cell"]:
        width = {0xAD: 3, 0xA9: 2, 0xC9: 2, 0xF0: 2, 0xD0: 2, 0x4C: 3, 0x60: 1}[image[pc]]
        code.append(f"{pc} {pc} {pc} {width} 0")
        pc += width
    assert pc == sym["glyphFilled_cell"]
    start = sym["glyphFilled"]
    params = [f"{pc + i} {pc + i} 1" for i in range(3)]
    # Role one is the board oracle, unused in this isolated run.
    plan = out / f"{name}.export"
    plan.write_text(
        "\n".join(
            [
                str(len(code)),
                *code,
                "1",
                f"{pc} {pc} 3",
                "2",
                f"{start} {start} 1 3",
                *params,
                "0 0 0 0",
                "0 1 0 0 0 0 0 0",
                "0 0",
                "0 0",
                "0",
            ]
        )
        + "\n"
    )
    return images, plan


def main():
    if not __debug__:
        raise RuntimeError("requires Python assertions")
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--before", type=Path)
    parser.add_argument("--after", type=Path)
    args = parser.parse_args()
    if bool(args.before) != bool(args.after):
        parser.error("provide both compilers or use existing emissions")
    out = args.output
    out.mkdir(exist_ok=True, parents=True)
    oracle = checker(out)
    prior = read(HISTORY / "round305-screen-page.json")
    compilers = (args.before or out / "zp64c-before", args.after or out / "zp64c-candidate")
    jobs, bindings, faults = [], [], []
    for index, name in enumerate(("original", "idiomatic"), 39):
        before, after = [out / f"{phase}-emissions/{index}/workload.prg" for phase in ("before", "after")]
        if args.before:
            env = dict(os.environ, ZEROPAGE_64TASS=str(command_tool("ZEROPAGE_64TASS", "64tass", "64tass")))
            for compiler, dest in [(args.before, before), (args.after, after)]:
                dest.parent.mkdir(parents=True, exist_ok=True)
                subprocess.run(
                    [compiler.resolve(), "compile", ROOT / prior["discovery"][index]["source"], "-o", dest],
                    env=env,
                    check=True,
                    capture_output=True,
                )
        plan = out / f"{name}.plan"
        binding = bind(name, before, after, plan, prior)
        images, special = exported(out, binding["source"], name, compilers)
        binding["export_sha256"] = sha(images[1])
        jobs.append((name, "export", *images, special))
        jobs.append((name, "reference", before, before, plan.with_suffix(".reference")))
        bindings.append(binding)
        raw = after.read_bytes()
        for addr in binding["mutations"]:
            damaged = out / "damaged.prg"
            data = bytearray(raw)
            data[addr - ORIGIN + 2] ^= 1
            damaged.write_bytes(data)
            q = subprocess.run(
                [oracle, before, damaged, plan, "keys"], check=False, capture_output=True, text=True
            )
            assert q.returncode == 5 and "native failure" in q.stderr, (addr, q.stderr)
            faults.append({"name": name, "pc": addr})
        jobs.extend((name, mode, before, after, plan) for mode in ("prefix", "display", *MODES))

    def run(job):
        name, mode, before, after, plan = job
        path = out / f"native-{name}-{mode}.log"
        with path.open("w") as log:
            subprocess.run(
                [oracle, before, after, plan, "predicate" if mode in ("export", "reference") else mode],
                stdout=log,
                stderr=log,
                check=True,
            )
        row = read(path)
        assert row["status"] == "green" and row["regressions"] == 0
        assert row["cycles"][0] == row["cycles"][1]
        if mode in ("export", "reference"):
            assert row["pairs"] == 131072
        else:
            old = next(
                v
                for v in prior["native"]["rows"] + prior["native"]["display"] + prior["native"]["prefix"]
                if v["mode"] == mode and v["name"] == name
            )
            assert row["pairs"] == old["pairs"] - (131072 if mode == "kernels" else 0)
            assert row["display_reads"] == 18 * row["binary_cells"]
            assert row["binary_cells"] == (40960 if mode == "cell" else 9 * row["board_oracles"][0])
            if mode != "kernels":
                assert row["cycles"][0] == old["cycles"][1]
                for key in (
                    "hardware_peak",
                    "real_jsrs",
                    "board_oracles",
                    "source_cuts",
                    "formal_bytes",
                    "source_masks",
                    "validated_return_payload_bytes",
                    "page_crossings",
                ):
                    assert row[key] == old[key], (name, mode, key, row[key], old[key])
        print(name, mode, row["pairs"], row["cycles"], flush=True)
        return dict(name=name, mode=mode, **row)

    with ThreadPoolExecutor(max_workers=2) as pool:
        rows = list(pool.map(run, jobs))
    exports = [r for r in rows if r["mode"] == "export"]
    reference = [r for r in rows if r["mode"] == "reference"]
    for r in reference:
        kernel = next(x for x in rows if x["name"] == r["name"] and x["mode"] == "kernels")
        old = next(x for x in prior["native"]["rows"] if x["name"] == r["name"] and x["mode"] == "kernels")
        assert kernel["cycles"][0] + r["cycles"][0] == old["cycles"][1]
    display = [r for r in rows if r["mode"] == "display"]
    prefix = [r for r in rows if r["mode"] == "prefix"]
    rows = [r for r in rows if r["mode"] in MODES]
    pairs = sum(r["pairs"] for r in rows)
    assert pairs == 1394214
    proof = {
        "status": "green",
        "pairs": pairs,
        "rows": rows,
        "exports": exports,
        "reference": reference,
        "display": display,
        "prefix": prefix,
        "bindings": bindings,
        "faults": faults,
        "engine_source_sha256": sha(out / "check.cpp"),
    }
    (out / "native-proof.json").write_text(json.dumps(proof, indent=2) + "\n")


if __name__ == "__main__":
    main()
