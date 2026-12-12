"""Reconstruct each R310 image and audit the reordered stores and first iteration with Peddle."""

from pathlib import Path

from call_calibration_measure import labels
from run_call_calibration import ROOT, sha
from verify_binary_stride import HISTORY, ORIGIN
from verify_display_arguments import verify, word
from verify_private_placement import checker, checker_source


def bind(name, before, after, plan, prior):
    ref = next(r for r in prior["native"]["bindings"] if r["name"] == name)
    assert sha(ROOT / ref["source"]) == ref["source_sha256"]
    assert sha(before) == ref["prg_sha256"][1]
    layout = HISTORY / f"round309-{name}.layout"
    assert sha(layout) == {
        "original": "6efa5de79137dab96ca8d18dc52d2dda23d5259d5d5efbf8a486c3ec0342ca3d",
        "idiomatic": "9f2e4a8b7bc8ae371915cb9f14096cb365172de8377bccf54b4bff8d1ca346f2",
    }[name]
    rows = iter(layout.read_text().splitlines())
    code = {}
    for _ in range(int(next(rows))):
        start, owner, widths = next(rows).split()
        pc = int(start)
        for width in map(int, widths):
            assert pc not in code
            code[pc] = width, int(owner)
            pc += width
    old, new = [labels(Path(str(path) + ".labels")) for path in (before, after)]
    left, right = [bytes(ORIGIN - 2) + path.read_bytes() for path in (before, after)]
    prefix = "zeropage_loop_inline_drawCell_pixelOffset_8_"
    ready = "zeropage_loop_mask_drawCell_8_ready"
    staged = "zeropage_forward_staged"
    assert old.keys() - new.keys() == {prefix + k for k in ("seed", "publish")}
    L, S, H, D = [old[k] for k in ("zeropage_forward_leaf", staged, "for_8_top", prefix + "decimal")]
    leaf, stage, top, cold = [new[k] for k in ("zeropage_forward_leaf", staged, "for_8_top", prefix + "decimal")]
    r = new[ready]
    assert old[ready] == H and D == H + 70 and r == top - 18
    assert old[prefix + "binary"] == new[prefix + "binary"] == 0x946
    assert left[L - 3:L] == bytes(3)
    names = "glyphColor drawBoard drawCell renderMode renderMessage renderOutcome render handleKey".split()
    order = sorted(names, key=old.get)
    ends = dict(zip(order, [old[k] for k in order[1:]] + [len(left)], strict=True))
    locations = list(range(old[order[0]]))
    for key in sorted(names, key=new.get):
        assert len(locations) == new[key]
        if key != "drawCell":
            locations.extend(range(old[key], ends[key]))
            continue
        locations.extend(range(old[key], L - 30))
        for offset in (-30, 9, -27, 15, -24, -21, -18, 21, -15, -12, -9, 27, 0, 3, 30):
            locations.extend(range(L + offset, L + offset + 3))
        locations.extend(range(L + 33, S))
        locations.extend(range(S + 3, H))
        assert len(locations) == r
        locations.extend([None] * 18)
        locations.extend(range(H, H + 20))
        locations.extend(range(D, ends[key]))
    move = {addr: i for i, addr in enumerate(locations) if addr is not None}
    assert len(move) + 18 == len(right) == len(left) - 53
    assert stage == move[S + 3]
    assert all(move[old[k]] == addr for k, addr in new.items() if k not in (ready, staged))
    rebuilt = bytearray(left[pc] if pc is not None else 0 for pc in locations)
    base = new["pixelOffset_base"]
    rebuilt[r:top] = (bytes.fromhex("18 a9 99 69 01 b0 0b a0 00 ae") + word(base + 1)
                      + b"\xad" + word(base) + b"\x4c" + word(0x946))
    assert left[L + 15] == 0x8d
    rebuilt[move[L + 15]] = 0x8e
    branches = relocated = removed = 0
    instructions = []
    for pc, (width, owner) in code.items():
        dest = move.get(pc, 65536)
        instructions.append(f"{pc} {pc} {dest} {width} {owner}")
        if dest == 65536:
            assert pc in (L - 6, L + 6, L + 12, L + 18, L + 24, S) or H + 20 <= pc < D
            removed += width
            continue
        assert move[pc + width - 1] == dest + width - 1
        if width == 3:
            addr = int.from_bytes(left[pc + 1:pc + 3], "little")
            if ORIGIN <= addr < len(left):
                target = stage if addr == S else r if addr == H and pc < H else move[addr]
                rebuilt[dest + 1:dest + 3] = word(target)
                relocated += addr != target
        elif left[pc] & 31 == 16:
            assert width == 2
            target = pc + 2 + int.from_bytes(left[pc + 1:pc + 2], "little", signed=True)
            delta = move[target] - dest - 2
            assert -128 <= delta <= 127
            assert (pc + 2) >> 8 != target >> 8 or (dest + 2) >> 8 == move[target] >> 8
            rebuilt[dest + 1] = delta & 255
            branches += 1
    pc = r
    for width in (1, 2, 2, 2, 2, 3, 3, 3):
        instructions.append(f"{65536 + pc} 65536 {pc} {width} {code[H][1]}")
        pc += width
    assert removed == 61 and pc == top and (r + 7) >> 8 == top >> 8 and rebuilt == right
    fields = [str(len(instructions)), *instructions]

    def count():
        fields.append(next(rows))
        return int(fields[-1])

    def pair(data=False):
        addr, alias, *rest = map(int, next(rows).split())
        assert addr == alias
        if data:
            assert all(move[addr + i] == move[addr] + i for i in range(rest[0]))
        fields.append(" ".join(map(str, [addr, move[addr], *rest])))
        return rest

    for _ in range(count()):
        pair(True)
    for _ in range(count()):
        result, params = pair()
        for _ in range(params):
            pair(True)
    fields.append(next(rows))
    pair()
    pair()
    assert count() == 0 and not list(rows)
    slots = [old["pixelOffset_base"], old["pixelOffset_base"] + 1, old["glyphFilled_cell"], old["glyphFilled_selected"]]
    killed = [old["drawCell_pixel"], old["pixelOffset_pixel"], old["pixelOffset_offset"], old["pixelOffset_offset"] + 1]
    sources = [old["drawCell_base"], old["drawCell_base"] + 1, old["drawCell_cell"], old["drawCell_selected"]]
    fields.append(" ".join(map(str, [L, leaf, S, stage, H, top, r, D, cold, old["for_8_done"],
                                     old["drawCell_for_8_index"], *slots, *killed, *sources])))
    plan.write_text("\n".join(fields) + "\n")
    faults = [leaf + i for i in (-32, -26, -14, -2)] + [stage + 1, r + 8, r + 10, r + 13, cold + 1]
    return dict(name=name, source=ref["source"], source_sha256=ref["source_sha256"],
                prg_sha256=[sha(before), sha(after)], layout_sha256=sha(layout), plan_sha256=sha(plan),
                branches=branches, relocations=relocated, removed_code=removed, removed_fill=10,
                inserted=18, fault_mode="cell", mutations=faults)


def engine(out):
    # Keep the shared Peddle interpreter, real call/return checks, typed
    # boundaries and scenario definitions. Three small windows have unequal
    # instruction counts. Audit their bus transactions at the join instead.
    src = checker_source()
    assert src.count(" unsigned start,stop;") == 1
    src = src.replace(" unsigned start,stop;", r"""
 unsigned L=0,leaf,S,stage,H=0,top,r,D,cold,done,counter;
 std::array<unsigned,4> pub,killed,sourceAt;
 bool enabled=std::string(argv[4])!="predicate";
 if(enabled){
  if(!(plan>>L>>leaf>>S>>stage>>H>>top>>r>>D>>cold>>done>>counter))return 4;
  for(auto slots:{&pub,&killed,&sourceAt})for(auto&at:*slots)if(!(plan>>at))return 4;
 }
 unsigned start,stop;""")
    src = src.replace("auto pairedPosition=[&](){return equal();};", r"""
  auto pairedPosition=[&](){return equal()||(enabled&&a.reg.pc==H&&b.reg.pc==r&&a.cpu()==b.cpu());};
  struct Trace{std::vector<Event>reads,writes;};
  auto walk=[](Machine&m,unsigned end,Trace&t){
   for(unsigned n=0;m.reg.pc!=end;++n){
    if(n>=32||!m.step()||m.hw||m.op==0x20||m.op==0x60||m.op==0x68||!m.io.empty())return false;
    t.reads.insert(t.reads.end(),m.reads.begin(),m.reads.end());
    t.writes.insert(t.writes.end(),m.writes.begin(),m.writes.end());
   }
   return true;
  };
  std::array<Event,4>moved;
  unsigned pending=0;
  bool early=false;""")
    guard = "   if(!equal()||a.memory"
    src = src.replace(guard, r"""
   if(enabled&&a.reg.pc==L-30){
    Trace x,y;
    if(early||pending||b.reg.pc!=leaf-36||!walk(a,L,x)||!walk(b,leaf,y)||!equal())return report(__LINE__);
    if(x.reads!=y.reads||x.writes.size()!=6||y.writes.size()!=10)return report(__LINE__);
    constexpr unsigned extra[]={1,3,6,9};
    for(int i=3;i>=0;--i){
     unsigned j=extra[i];moved[i]=y.writes[j];
     if(moved[i].at!=pub[i]||moved[i].value!=y.writes[j-1].value)return report(__LINE__);
     y.writes.erase(y.writes.begin()+j);
    }
    if(x.writes!=y.writes)return report(__LINE__);
    early=true;continue;
   }
   if(enabled&&a.reg.pc==L+3){
    Trace x,y;
    if(!early||b.reg.pc!=leaf+3||!walk(a,S+8,x)||!walk(b,stage+5,y)||!equal())return report(__LINE__);
    if(x.reads.size()!=5||!y.reads.empty()||x.writes.size()!=6||y.writes.size()!=2)return report(__LINE__);
    if(x.writes[0]!=y.writes[0]||x.writes[5]!=y.writes[1]||x.reads[4]!=x.reads[1])return report(__LINE__);
    for(unsigned i=0;i<4;++i)
     if(x.reads[i].at!=sourceAt[i]||x.reads[i].value!=moved[i].value||x.writes[i+1]!=moved[i])return report(__LINE__);
    early=false;continue;
   }
   if(enabled&&a.reg.pc==H&&a.memory[counter]<9){
    Trace x,y;
    if(early||pending||a.cpu()!=b.cpu()||(b.reg.pc!=r&&b.reg.pc!=top))return report(__LINE__);
    if(a.getP()&8){
     if(!walk(a,D,x)||!walk(b,cold,y)||!equal()||x.reads!=y.reads||x.writes!=y.writes)return report(__LINE__);
     if((a.getP()&9)!=9)return report(__LINE__);
    }else{
     if(b.reg.pc!=r||a.memory[counter]||!walk(a,0x946,x)||!walk(b,0x946,y)||!equal())return report(__LINE__);
     if(x.writes.size()!=4||!y.writes.empty()||x.reads.size()!=4||y.reads.size()!=2)return report(__LINE__);
     if(x.reads[0].at!=counter||x.reads[1].at!=killed[1]||x.reads[2]!=y.reads[0]||x.reads[3]!=y.reads[1]||
        y.reads[0].at!=pub[1]||y.reads[1].at!=pub[0])return report(__LINE__);
     unsigned values[]={0,0,a.reg.a,a.reg.x};
     for(unsigned i=0;i<4;++i)if(x.writes[i].at!=killed[i]||x.writes[i].value!=values[i])return report(__LINE__);
     pending=15;
    }
    continue;
   }
   if(enabled&&a.reg.pc==done&&pending)return report(__LINE__);
""" + guard)
    src = src.replace("   ++steps;", r"""
   if(early||pending){
    for(auto e:a.reads)for(unsigned i=0;i<4;++i)
     if((early&&e.at==pub[i])||((pending&(1u<<i))&&e.at==killed[i]))return report(__LINE__);
    for(auto e:a.writes)for(unsigned i=0;i<4;++i){
     if(early&&e.at==pub[i])return report(__LINE__);
     if(e.at==killed[i])pending&=~(1u<<i);
    }
   }
   ++steps;""")
    src = src.replace("if(count>=10000000", "if(early||pending||count>=10000000")
    return checker(out, src)


if __name__ == "__main__":
    verify(__doc__, "round309-recurrence-clone.json", engine, bind)
