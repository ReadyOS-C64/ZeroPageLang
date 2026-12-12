"""Measured stack policy costs before selecting the next rewrite bundle."""
import collections,inspect,json,re,sys
from pathlib import Path
sys.path.insert(0,'scripts');from optimization_report import digest
from call_calibration_protocol import cases
from byte_call_protocol import cases as byte_cases
from parameter_alias_protocol import cases as xor_cases
sys.path.insert(0,'build/opt-after/round198');import impact_common as native
sys.path.insert(0,'build/opt-after/round201/proof');from bind import assemble
w=Path('build/opt-after/round213');out=w/'census';out.mkdir(exist_ok=True);index={}
def collect(d,path):
 if isinstance(d,list):
  for r in d:collect(r,path)
 elif isinstance(d,dict):
  if d.get('prg_sha256')and'cases_detail'in d and'metrics'in d:index[d['prg_sha256']]=(d,path)
  else:
   for r in d.values():
    if isinstance(r,(dict,list)):collect(r,path)
for n in range(151,213):
 for p in sorted(Path(f'build/opt-after/round{n}').rglob('*measurements.json')):collect(json.loads(p.read_text()),p)
source=inspect.getsource(native.trace).replace('def trace(','def category_trace(').replace('sites={r[','regions=collections.Counter();sites={r[').replace("  else:raise AssertionError('independent trace budget')","   regions[info['groups'][phase].get(pc,'arithmetic_control')]+=cycles\n  else:raise AssertionError('independent trace budget')").replace('return dict(cycles=r.cycles,','return dict(cycle_categories=dict(regions),cycles=r.cycles,');namespace=dict(vars(native));exec(source,namespace);trace=namespace['category_trace'];rows=[];files=[Path(__file__),Path(native.__file__),native.LIBRARY]
for r in json.loads(Path('build/opt-after/round212/production/profile-builds.json').read_text()):
 if 'stack'not in r['compiler']:continue
 image=Path(r['artifact']);metric,mp=index[digest(image)];assembly=assemble(r['compiler']+'-'+r['workload'],Path(str(image)+'.asm').read_text(),image,out);group={}
 for i,line in enumerate(assembly['lines']):
  t=line.strip()
  if not re.fullmatch(r'[a-z]{3}(?: .*)?',t):continue
  category='pointer_fields'if'zeropage_stack_sp'in t or'zeropage_stack_fp'in t else'hardware_spill'if t in('pha','pla')else'call_return'if t=='rts'or t.startswith('jsr ')else'caller_io'if'(zeropage_ptr_tmp)'in t else'frame_data'if re.search(r'\$c[89][0-9a-f]{2}',t)else'arithmetic_control';group[assembly['pc'](i)]=category
 info=dict(decoded=[{}],labels=[assembly['labels']],snapshots=[{}],groups=[group]);case_source=xor_cases if r['workload']=='xor'else byte_cases if r['workload'].startswith('byte_')else cases;inputs=list(case_source(r['workload']));selected=[next(c for c in inputs if c.count==count)for count in(1,255)];details={c['name']:c for c in metric['cases_detail']}
 for case in selected:
  observed=trace(image,info,0,details[case.name],case=case);rows.append(dict(profile=r['compiler'],workload=r['workload'],source=r['source'],case=case.name,count=case.count,observed=observed));print(r['compiler'],r['workload'],case.count,observed['cycle_categories'],flush=True)
 files.extend([mp,image,*assembly['files']])
(out/'proof.json').write_text(json.dumps(dict(status='green',rows=rows,method='Actual native Peddle instruction/opcode/cycle replay at count1/255 for all11 stack-policy profiles; exact saved image hashes bind prior per-case timing evidence. Categories are instruction-owned costs, not an estimate of total calling overhead; setup immediate loads are still arithmetic_control. This is baseline evidence, not an optimization gain.',sha256={str(p):digest(p)for p in files}),indent=2)+'\n')
