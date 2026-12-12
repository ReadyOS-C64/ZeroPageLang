"""Read-only next-pass evidence; no assembly rewrite or speedup is claimed."""
import collections,json,re,sys
from pathlib import Path
sys.path.insert(0,'scripts');sys.path.insert(0,'build/opt-after/round183/native')
from optimization_report import digest
from arena_addresses import Proof
from assignments import symbols
from call_calibration_protocol import cases
w=Path('build/opt-after/round183');manifest=w/'calls/zeropage-builds.json';build=next(r for r in json.loads(manifest.read_text())if r['compiler']=='zeropage-stack'and r['workload']=='branch');image=Path(build['artifact']);text=Path(str(image)+'.asm').read_text();hot=w/'hot/proof.json'
class Stores(Proof):
 def __init__(self,*args):super().__init__(*args);self.observed=collections.defaultdict(set)
 def step(self,index,state,op,arg):
  if op in('sta','stx','sty')and re.fullmatch(r'zeropage_stack_(?:sp|fp)(?:\+1)?',arg):
   reg={'sta':0,'stx':1,'sty':2}[op];self.observed[index].add((dict(state.memory).get(self.direct(arg)),state.regs[reg]))
  return super().step(index,state,op,arg)
proof=Stores(text,symbols(image));proof.run();eligible=[i for i,values in proof.observed.items()if values and all(a is not None and a==b for a,b in values)];assert len(eligible)==1;index=eligible[0];assert proof.lines[index].strip()=='sty zeropage_stack_sp+1'and proof.observed[index]=={(0xc8,0xc8)}
rows=[];data=image.read_bytes();origin=int.from_bytes(data[:2],'little')
for r in json.loads(hot.read_text())['rows']:
 if r['compiler']!='zeropage-stack'or r['workload']!='branch':continue
 sites=[s for s in r['sites']if s['statement']=='sty zeropage_stack_sp+1'and s['owner']=='function:workload_run'];assert len(sites)==1;site=sites[0];offset=2+site['pc']-origin;assert data[offset:offset+2]==bytes([0x84,proof.labels['zeropage_stack_sp']+1]);assert site['cycles']==3*site['executions'];call=next(c for c in r['calls']if c['target']=='workload_charge');assert call['count']==site['executions'];rows.append(dict(case=r['case'],site=site,potential_instruction_cycles=site['cycles']))
assert len(rows)==2;iterations=sum(v.count for v in cases('branch'));assert iterations==12100
result=dict(status='green',phase='next target only, not implemented',statement=proof.lines[index].strip(),old_source_line=index,abstract_before_values=[list(p)for p in proof.observed[index]],observed_contexts=proof.call_contexts,profiled_rows=rows,potential_code_bytes=2,potential_protocol_instruction_cycles=3*iterations,method='Unmodified independent main/callee byte interpreter records the actual source register and old pointer byte before each SP/FP store. Exactly one statement is idempotent across all abstract returning contexts: STY SP+1 sees oldC8/sourceYC8. Actual frozen binary bytes are84 F8. Existing long/canonical hot profiles execute it255/80 times at3cycles each. Keep LDY because Y/NZ remain live; source-private/observer, full pointer-value, raw ABI, source and physical-event proofs are required before deleting any store. Page effects and all net gains remain unmeasured for this proposed pass.',sha256={str(p):digest(p)for p in[Path(__file__),w/'native/arena_addresses.py',w/'zp64c-after',manifest,hot,image,*[Path(str(image)+s)for s in('.asm','.labels','.zpmap.json')],Path(build['source'])]})
(w/'next-stack-stores.json').write_text(json.dumps(result,indent=2)+'\n');print('next target: old/source C8 at STY SP+1;255/80 stores cost765/240cy;36300 instruction cycles opportunity; no changes made')
