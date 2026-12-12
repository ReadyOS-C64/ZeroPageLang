"""Audit the staged argument rewrite and the final layout against R307."""

import argparse
import hashlib
import json
import os
import subprocess
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

from call_calibration_measure import labels
from run_call_calibration import ROOT, command_tool, sha
from verify_binary_stride import HISTORY, MODES, ORIGIN, read
from verify_private_placement import checker, checker_source, exported


def word(n):
    return n.to_bytes(2, 'little')


def bind(name, before, after, plan, prior):
    ref = next(r for r in prior['native']['bindings'] if r['name'] == name)
    assert ref['source_sha256'] == sha(ROOT / ref['source'])
    assert sha(before) == ref['prg_sha256'][1]
    src = HISTORY / f'round307-{name}.layout'
    # Compressed instruction widths and owner IDs followed by the R306
    # post-placement data and function records. R307 left both PRGs intact.
    assert sha(src) == {
        "original": "f5ef1fb37d9f84241d366498cb2b077ad5959fb41f3e0bd019bdd64d3c2823ee",
        "idiomatic": "29cb6a1c5c00323e3b9d8a53aa45af1e776898d18c03078e47537ef85a1ac1c3",
    }[name]
    rows = iter(src.read_text().splitlines())
    instructions = {}
    for _ in range(int(next(rows))):
        start, owner, widths = next(rows).split()
        pc = int(start)
        for w in map(int, widths):
            assert pc not in instructions
            instructions[pc] = (w, int(owner))
            pc += w
    old, new = [labels(Path(str(p) + '.labels')) for p in (before, after)]
    left, right = [bytes(ORIGIN - 2) + path.read_bytes() for path in (before, after)]
    assert len(left) - len(right) == 22 and old.keys() == new.keys()
    names = 'glyphColor drawBoard drawCell renderMode renderMessage renderOutcome render handleKey'.split()
    args = [old[f'zeropage_call_arg_{i}'] for i in range(6)]
    cursor = old['drawBoard_cursor']
    start = old['drawBoard']
    end = old['zeropage_scheduled_call_drawBoard_9']

    def site(seq, lo=start, hi=end):
        hits = [pc for pc in instructions if lo <= pc < hi and left.startswith(seq, pc)]
        assert len(hits) == 1, (seq.hex(), hits)
        return hits[0]

    packet = site(b'\xa2\x04\x8d' + word(args[0]))
    cell = site(b'\x8d' + word(args[2]))
    last = site(b'\xad' + word(cursor) + b'\x8d' + word(args[4]))
    leaf = site(b'\x8d' + word(args[0]) + bytes([0x8d]) + word(old['cellOffset_index']), old['drawCell'], old['zeropage_forward_leaf'])
    stores = {packet + 2: args[0], packet + 5: args[0] + 1, packet + 10: args[1],
              packet + 13: args[1] + 1, cell: args[2], last + 3: args[4], leaf: args[0]}
    for pc, addr in stores.items():
        assert left[pc] == (0x8e if addr in (args[0] + 1, args[1] + 1) else 0x8d)
        assert left[pc + 1:pc + 3] == word(addr)
    assert left[packet + 8:packet + 10] == bytes([0xa2, 216])
    removed = sorted([*stores, packet, packet + 8, last])
    inserted = {site(b'\x8e' + word(old['drawCell_color'] + 1)) + 3: packet + 13,
                site(b'\x8d' + word(old['drawCell_cursor'])) + 3: last + 3}
    # Give every old byte a destination, including padding, unlabelled
    # operands and data. Only the explicitly bound stores can be inserted.
    order = sorted(names, key=old.get)
    ranges = dict(zip(order, [old[k] for k in order[1:]] + [len(left)], strict=True))
    locations = list(range(old[order[0]]))
    added = []
    for key in sorted(names, key=new.get):
        assert len(locations) == new[key]
        pc = old[key]
        while pc < ranges[key]:
            if pc in inserted:
                added.append((len(locations), inserted[pc]))
                locations.extend([None] * 3)
            if pc in removed:
                pc += instructions[pc][0]
            else:
                locations.append(pc)
                pc += 1
    move = {addr: i for i, addr in enumerate(locations) if addr is not None}
    assert len(locations) == len(right) and len(move) == len(right) - 6
    assert all(move.get(pc) == new[key] for key, pc in old.items())
    rebuilt = bytearray(left[i] if i is not None else 0 for i in locations)
    branches = relocated = 0
    code = []
    for pc, (w, owner) in instructions.items():
        code.append(f'{pc} {pc} {move.get(pc, 65536)} {w} {owner}')
        if pc in removed:
            continue
        newpc = move[pc]
        if w == 3:
            addr = int.from_bytes(left[pc + 1:pc + 3], 'little')
            if ORIGIN <= addr < len(left):
                rebuilt[newpc + 1:newpc + 3] = word(move[addr])
                relocated += move[addr] != addr
        elif left[pc] & 31 == 16:
            assert w == 2
            target = pc + 2 + int.from_bytes(left[pc + 1:pc + 2], 'little', signed=True)
            delta = move[target] - newpc - 2
            assert -128 <= delta <= 127
            assert (pc + 2) >> 8 != target >> 8 or (newpc + 2) >> 8 == move[target] >> 8
            rebuilt[newpc + 1] = delta & 255
            branches += 1
    for pc, producer in added:
        code.append(f'{pc + 65536} 65536 {pc} 3 {instructions[producer][1]}')
        rebuilt[pc:pc + 3] = bytes([left[producer]]) + word(move[stores[producer]])
    assert len(removed) == 10 and len(added) == 2
    assert rebuilt == right
    fields = [str(len(code)), *code]

    def pair():
        addr, alias, *rest = map(int, next(rows).split())
        assert addr == alias
        fields.append(' '.join(map(str, [addr, move[addr], *rest])))
        return rest

    def count():
        fields.append(next(rows))
        return int(fields[-1])

    for _ in range(count()):
        pair()
    for _ in range(count()):
        result, params = pair()
        for _ in range(params):
            pair()
    fields.append(next(rows))
    pair()
    pair()
    assert count() == 0 and not list(rows)
    fields.append(' '.join(map(str, [*removed, *(pc for pc, _ in added), cursor, *args])))
    plan.write_text('\n'.join(fields) + '\n')
    retained = (start + 2, cell + 3, cell + 6, cell + 9, end, old['drawCell'], leaf + 3)
    faults = [pc + 1 for pc, _ in added] + [move[pc] + 1 for pc in retained]
    return dict(name=name, source=ref['source'], source_sha256=ref['source_sha256'],
                prg_sha256=[sha(before), sha(after)], layout_sha256=sha(src), plan_sha256=sha(plan),
                branches=branches, relocations=relocated, removed=removed, inserted=added, mutations=faults)


def staged_checker(out):
    # Reuse R306's trace decoder, typed call checks, hardware journal,
    # screen oracle and unmodified case domains. Advance one side only
    # at bound sites. No other instruction or data traffic may disappear.
    src = checker_source()
    baseline = read(HISTORY / 'round306-private-placement.json')
    assert hashlib.sha256(src.encode()).hexdigest() == baseline['native']['engine_source_sha256']
    src = src.replace(' unsigned start,stop;', r'''
 std::array<unsigned,10> removed{};
 std::array<unsigned,2> added{};
 std::array<unsigned,6> slots{};
 unsigned cursor=0;
 const bool staged=std::string(argv[4])!="predicate";
 if(staged){
    for(auto &pc:removed) if(!(plan>>pc)) return 4;
    for(auto &pc:added) if(!(plan>>pc)) return 4;
    if(!(plan>>cursor)) return 4;
    for(auto &addr:slots) if(!(plan>>addr)) return 4;
 }
''')
    first = src.index('  auto equal=')
    end = src.index('   for(const auto&m:p.markers)', first)
    src = src[:first] + r'''
  unsigned omitCount=0,insertCount=0;
  uint64_t diff=0;
  constexpr uint64_t A=255, X=255<<8, NZ=uint64_t(0x82)<<24;
  auto equal=[&](){return ((a.cpu()^b.cpu())&~diff)==0&&a.identity(a.reg.pc)==b.identity(b.reg.pc);};
  auto scratchEqual=[&](){
     if(!staged) return true;
     for(auto at:slots){
        auto it=std::find_if(p.objects.begin(),p.objects.end(),[&](const Data& d){
           return d.at[0]<=at && at+2<=d.at[0]+d.size;
        });
        if(it==p.objects.end()||a.word(at)!=b.word(it->at[1]+at-it->at[0]))return false;
     }
     return true;
  };
  while(count++<10000000){
   if(staged){
    auto it=std::find(removed.begin(),removed.end(),a.reg.pc);
    if(it!=removed.end()){
     unsigned k=it-removed.begin();
     auto prev=a.cpu();
     if(!a.step()||!a.io.empty())return report(__LINE__);
     if(k==0||k==3||k==7){
        bool loadA=k==7;
        unsigned value=loadA?a.memory[cursor]:(k?216:4);
        if(a.op!=(loadA?0xad:0xa2)||!a.writes.empty()||a.reads.size()!=unsigned(loadA)||
           (loadA&&(a.reads[0].at!=cursor||a.reads[0].value!=value)))return report(__LINE__);
        uint64_t changed=(loadA?A:X)|NZ;
        if(((a.cpu()^prev)&~changed)||(loadA?a.reg.a:a.reg.x)!=value||
           (a.getP()&0x82)!=((value&128)|(value?0:2)))return report(__LINE__);
        diff|=changed;
     }else{
        unsigned dst[]={0,slots[0],slots[0]+1,0,slots[1],slots[1]+1,slots[2],0,slots[4],slots[0]};
        bool high=k==2||k==5;
        if(a.cpu()!=prev||a.op!=(high?0x8e:0x8d)||!a.reads.empty()||a.writes.size()!=1||
           a.writes[0].at!=dst[k]||a.writes[0].value!=(high?a.reg.x:a.reg.a))return report(__LINE__);
     }
     ++omitCount;
     continue;
    }
    auto add=std::find(added.begin(),added.end(),b.reg.pc);
    if(add!=added.end()){
      bool high=add==added.begin();
      auto prev=b.cpu();
      if(!b.step()||b.op!=(high?0x8e:0x8d)||b.cpu()!=prev||!b.reads.empty()||!b.io.empty()||
          b.writes.size()!=1||b.writes[0].at!=(high?slots[1]+1:slots[4])||
          b.writes[0].value!=(high?216:a.memory[cursor]))return report(__LINE__);
      ++insertCount;
      continue;
    }
   }
   if(!equal()||a.memory[a.reg.pc]!=b.memory[b.reg.pc])return report(__LINE__);
   if(a.reg.pc==0xffe4 && (diff||!scratchEqual()))return report(__LINE__);
   if(diff){
      // Exhaustive whitelist while a physical register may differ.
      // Only unindexed or Y-indexed loads overwrite A/X here.
      switch(a.memory[a.reg.pc]){
        case 0xa9:case 0xad:case 0xb9:case 0xb1:diff&=~(A|NZ);break;
        case 0xa2:case 0xae:case 0xbe:diff&=~(X|NZ);break;
        case 0x20:case 0x4c:break;
        case 0x8d:case 0x85:case 0xa8:if(diff&A)return report(__LINE__);break;
        case 0xc9:case 0xcd:if(diff&A)return report(__LINE__);diff&=~NZ;break;
        case 0xf0:case 0xd0:if(diff&NZ)return report(__LINE__);break;
        case 0x90:case 0xb0:break;
        case 0x8c:break;
        default:std::fprintf(stderr,"unproved consumer %04x op%02x\n",a.reg.pc,a.memory[a.reg.pc]);return report(__LINE__);
      }
   }
''' + src[end:]
    src = src.replace('!(a.cpu()==b.cpu()&&pairedPosition())', '((a.cpu()^b.cpu())&~diff)')
    src = src.replace('  if(count>=10000000', r'''
  if(staged){
     if(diff||!scratchEqual()||insertCount%2||omitCount!=45*insertCount+unsigned(role==7))return report(__LINE__);
     // Nine cells per board, ten deleted instructions per cell.
     // Each cell saves 36 cycles. Two preheader stores cost eight.
     unsigned saving=316*(insertCount/2)+4*unsigned(role==7);
     if(a.clock-b.clock<saving)return report(__LINE__);
  }
  if(count>=10000000''')
    return checker(out, src)


def verify(description, history, build_checker, bind_images):
    if not __debug__:
        raise RuntimeError("requires Python assertions")
    parser = argparse.ArgumentParser(description=description)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--before", type=Path)
    parser.add_argument("--after", type=Path)
    args = parser.parse_args()
    if bool(args.before) != bool(args.after):
        parser.error("provide both compilers or use existing emissions")
    out = args.output
    out.mkdir(exist_ok=True, parents=True)
    oracle = build_checker(out)
    prior = read(HISTORY / history)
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
        binding = bind_images(name, before, after, plan, prior)
        images, special = exported(out, binding["source"], name, compilers)
        binding["export_sha256"] = sha(images[1])
        jobs.append((name, "export", *images, special))
        bindings.append(binding)
        raw = after.read_bytes()
        for addr in binding["mutations"]:
            damaged = out / "damaged.prg"
            data = bytearray(raw)
            data[addr - ORIGIN + 2] ^= 1
            damaged.write_bytes(data)
            mode = binding.get("fault_mode", "keys")
            q = subprocess.run(
                [oracle, before, damaged, plan, mode], check=False, capture_output=True, text=True
            )
            assert q.returncode == 5 and "native failure" in q.stderr, (addr, q.stderr)
            faults.append({"name": name, "pc": addr})
        jobs.extend((name, mode, before, after, plan) for mode in ("prefix", "display", *MODES))

    def run(job):
        name, mode, before, after, plan = job
        path = out / f"native-{name}-{mode}.log"
        with path.open("w") as log:
            subprocess.run(
                [oracle, before, after, plan, "predicate" if mode == "export" else mode],
                stdout=log,
                stderr=log,
                check=True,
            )
        row = read(path)
        assert row["status"] == "green" and row["regressions"] == 0
        assert row["cycles"][0] >= row["cycles"][1]
        if mode == "export":
            assert row["pairs"] == 131072
        else:
            old = next(
                v
                for v in prior["native"]["rows"] + prior["native"]["display"] + prior["native"]["prefix"]
                if v["mode"] == mode and v["name"] == name
            )
            assert row["pairs"] == old["pairs"]
            assert row["display_reads"] == 18 * row["binary_cells"]
            assert row["binary_cells"] == (40960 if mode == "cell" else 9 * row["board_oracles"][0])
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
        "display": display,
        "prefix": prefix,
        "bindings": bindings,
        "faults": faults,
        "engine_source_sha256": sha(out / "check.cpp"),
    }
    (out / "native-proof.json").write_text(json.dumps(proof, indent=2) + "\n")


if __name__ == "__main__":
    verify(__doc__, "round306-private-placement.json", staged_checker, bind)
