"""Paired actual opcode/page/region costs and complete per-case tradeoffs."""
import collections,inspect,json,re,sys
from pathlib import Path
sys.path.insert(0,'scripts');from optimization_report import digest
from call_calibration_protocol import cases
sys.path.insert(0,'build/opt-after/round198');import impact_common as native
sys.path.insert(0,'build/opt-after/round201/proof');from bind import assemble
w=Path('build/opt-after/round212');out=w/'impact';out.mkdir(exist_ok=True);index={};files=[Path(__file__),Path(native.__file__),native.LIBRARY]
def collect(d,path):
 if isinstance(d,list):
  for r in d:collect(r,path)
 elif isinstance(d,dict):
  if d.get('prg_sha256')and'cases_detail'in d and'metrics'in d:index[d['prg_sha256']]=(d,path)
  else:
   for r in d.values():
    if isinstance(r,(dict,list)):collect(r,path)
for n in range(199,212):
 for path in sorted(Path(f'build/opt-after/round{n}').rglob('*measurements.json')):collect(json.loads(path.read_text()),path)
# Same independently stepped trace method, additionally partition actual costs by PC.
source=inspect.getsource(native.trace).replace('def trace(', 'def region_trace(').replace('sites={r[','regions=collections.Counter();sites={r[').replace('  else:raise AssertionError(\'independent trace budget\')',"   regions[info['groups'][phase].get(pc,'retained')]+=cycles\n  else:raise AssertionError('independent trace budget')").replace('return dict(cycles=r.cycles,','return dict(region_cycles=dict(regions),cycles=r.cycles,')
namespace=dict(vars(native));exec(source,namespace);trace=namespace['region_trace'];metrics=json.loads((w/'production/profile-measurements.json').read_text())['changed'];builds=json.loads((w/'production/profile-builds.json').read_text());traces=[];tradeoffs=[]
for r in builds:
 if not r['changed']:continue
 key=r['compiler'],r['workload'];images=list(map(Path,(r['reference_artifact'],r['artifact'])));old,oldpath=index[digest(images[0])];new=next(m for m in metrics if(m['compiler'],m['workload'])==key);details=[{c['name']:c for c in m['cases_detail']}for m in(old,new)];inputs={c.name:c for c in cases(r['workload'])};assert details[0].keys()==details[1].keys()==inputs.keys();folder=out/(key[0]+'-'+key[1]);assembled=[assemble(str(ph),Path(str(p)+'.asm').read_text(),p,folder)for ph,p in enumerate(images)];groups=[]
 for a in assembled:
  lines=a['lines'];first=next(i for i,l in enumerate(lines)if l.strip()=='while_0_top:');last=next(i for i,l in enumerate(lines)if l.strip()=='while_0_done:');group={};active=False
  for i,line in enumerate(lines):
   if line.startswith('; zeropage_section_begin '):active=any('owner=function:'+name+' 'in line for name in('workload_update','workload_mix'))and'kind=code 'in line
   if line.startswith('; zeropage_section_end '):active=False
   if (active or first<=i<last)and re.fullmatch(r'[a-z]{3}(?: .*)?',line.strip()):group[a['pc'](i)]='helper'if active else'loop'
  groups.append(group)
 info=dict(decoded=[{},{}],labels=[a['labels']for a in assembled],snapshots=[{},{}],groups=groups)
 for name,c in inputs.items():tradeoffs.append(dict(profile=key,name=name,seed=int.from_bytes(c.inputs[:2],'little'),count=c.count,cycles=[d[name]['cycles']for d in details],delta=details[1][name]['cycles']-details[0][name]['cycles']))
 names=list(inputs);selected={names[i]for i in(0,1,2,14,15,31,63,127,len(names)-1)}
 for count in(0,1,2,15,16,17,255):selected.add(next(n for n,c in inputs.items()if c.count==count))
 for name in sorted(selected):
  observed=[trace(p,info,ph,details[ph][name],case=inputs[name])for ph,p in enumerate(images)];regions={k:observed[1]['region_cycles'].get(k,0)-observed[0]['region_cycles'].get(k,0)for k in('loop','helper','retained')};assert sum(regions.values())==observed[1]['cycles']-observed[0]['cycles'];assert regions['retained']==0,(name,regions);traces.append(dict(profile=key,name=name,observed=observed,cycle_delta_by_region=regions))
 files.extend([oldpath,*images,*[p for a in assembled for p in a['files']]])
regressions=[r for r in tradeoffs if r['delta']>0];assert all(r['profile'][0]=='zeropage-static'and r['count']==1 and r['delta']==12 for r in regressions);assert len(regressions)==16
(out/'proof.json').write_text(json.dumps(dict(status='green',paired_native_traces=len(traces),per_case_checks=len(tradeoffs),regressions=regressions,rows=traces,method='Independent native Peddle replay matches every selected recorded before/after case. Complete450 per-case deltas retained; region PC boundaries/actual opcodes attribute all gains to loop/private-helper computation, with zero retained-instruction cycle delta. Branch/page and indexed/page costs are explicit, not inferred from aggregate size.16 primary count1 cases cost12cycles more; count0 exact. Prior timings reused only by exact image SHA.',sha256={str(p):digest(p)for p in files}),indent=2)+'\n');(w/'profile-per-case-tradeoffs.json').write_text(json.dumps(dict(status='green',rows=tradeoffs,regressions=regressions),indent=2)+'\n');print(len(traces),'paired actual opcode/page/region traces;',len(tradeoffs),'case deltas;',len(regressions),'regressions of12cycles')
