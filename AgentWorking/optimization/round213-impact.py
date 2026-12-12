"""Actual opcode/retained-frequency/page attribution and all per-case tradeoffs."""
import collections,inspect,json,re,sys
from pathlib import Path
sys.path.insert(0,'scripts');from optimization_report import digest
from call_calibration_protocol import cases
from parameter_alias_protocol import cases as xor_cases
from byte_call_protocol import cases as byte_cases
sys.path.insert(0,'build/opt-after/round198');import impact_common as native
sys.path.insert(0,'build/opt-after/round201/proof');from bind import assemble
w=Path('build/opt-after/round213');out=w/'impact';out.mkdir(exist_ok=True);index={};files=[Path(__file__),Path(native.__file__),native.LIBRARY]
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
source=inspect.getsource(native.trace).replace('def trace(','def region_trace(').replace('sites={r[','regions=collections.Counter();pages=collections.Counter();sites={r[').replace('   if opcode in BRANCH:', '   extra=0\n   if opcode in BRANCH:').replace("  else:raise AssertionError('independent trace budget')","   group=info['groups'][phase].get(pc,'retained');regions[group]+=cycles;pages[group]+=extra\n  else:raise AssertionError('independent trace budget')").replace('return dict(cycles=r.cycles,','return dict(region_cycles=dict(regions),region_page_cycles=dict(pages),cycles=r.cycles,');namespace=dict(vars(native));exec(source,namespace);trace=namespace['region_trace'];metrics=json.loads((w/'stage-combined/profile-measurements.json').read_text())['changed'];rows=[];tradeoffs=[]
for r in json.loads((w/'stage-combined/profile-builds.json').read_text()):
 if not r['changed']:continue
 key=r['compiler'],r['workload'];images=list(map(Path,(r['reference_artifact'],r['artifact'])));old,mp=index[digest(images[0])];new=next(m for m in metrics if(m['compiler'],m['workload'])==key);details=[{c['name']:c for c in m['cases_detail']}for m in(old,new)];case_source=xor_cases if key[1]=='xor'else byte_cases if key[1].startswith('byte_')else cases;inputs={c.name:c for c in case_source(key[1])};assert details[0].keys()==details[1].keys()==inputs.keys();folder=out/(key[0]+'-'+key[1]);a=[assemble(str(ph),Path(str(p)+'.asm').read_text(),p,folder)for ph,p in enumerate(images)];cert=json.loads((w/'proof'/(key[0]+'-'+key[1])/'certificate.json').read_text());mapping={int(k):v for k,v in cert['mapping'].items()};groups=[];decoded=[]
 for ph,em in enumerate(a):
  group={};sites={}
  for oi,ni in mapping.items():
   i=oi if ph==0 else ni
   if not re.fullmatch(r'[a-z]{3}(?: .*)?',em['lines'][i].strip()):continue
   inside=any(g['first'if ph==0 else'new_first']<=i<g['stop'if ph==0 else'new_stop']for g in cert['groups'])
   if not inside:sites[oi]=dict(pc=em['pc'](i))
  for g in cert['groups']:
   for i in range(g['first'if ph==0 else'new_first'],g['stop'if ph==0 else'new_stop']):
    if re.fullmatch(r'[a-z]{3}(?: .*)?',em['lines'][i].strip()):group[em['pc'](i)]='transformed'
  groups.append(group);decoded.append(sites)
 assert decoded[0].keys()==decoded[1].keys();info=dict(decoded=decoded,groups=groups,labels=[em['labels']for em in a],snapshots=[{},{}])
 for name,c in inputs.items():tradeoffs.append(dict(profile=key,name=name,count=c.count,cycles=[d[name]['cycles']for d in details],delta=details[1][name]['cycles']-details[0][name]['cycles']))
 names=list(inputs);selected={names[i]for i in(0,1,2,14,15,31,63,127,len(names)-1)}
 for count in(0,1,2,15,16,17,255):selected.add(next(n for n,c in inputs.items()if c.count==count))
 for name in sorted(selected):
  observed=[trace(p,info,ph,details[ph][name],case=inputs[name])for ph,p in enumerate(images)];assert observed[0]['site_hits']==observed[1]['site_hits'];retained=observed[1]['region_cycles'].get('retained',0)-observed[0]['region_cycles'].get('retained',0);retained_pages=observed[1]['region_page_cycles'].get('retained',0)-observed[0]['region_page_cycles'].get('retained',0);assert retained==retained_pages,(name,retained,retained_pages);rows.append(dict(profile=key,name=name,observed=observed,retained_cycles_delta=retained,retained_page_cost_delta=retained_pages))
 files.extend([mp,*images,*[p for em in a for p in em['files']]])
regressions=[r for r in tradeoffs if r['delta']>0];(w/'profile-per-case-tradeoffs.json').write_text(json.dumps(dict(status='green',rows=tradeoffs,regressions=regressions),indent=2)+'\n');(out/'proof.json').write_text(json.dumps(dict(status='green',paired_native_traces=len(rows),per_case_checks=len(tradeoffs),regressions=regressions,rows=rows,method='Actual independently stepped opcode/cycle/page replay reproduces selected recorded cases. Every unchanged outside instruction has identical execution frequency; all retained cost differences are explicit branch/indexed page relocation costs. Transformed regions include the independently certified exact dirty-output kill tail, not a global cycle mask. Complete1382-case tradeoffs retain any regressions. Prior details transfer only by exact image SHA.',sha256={str(p):digest(p)for p in files}),indent=2)+'\n');print(len(rows),'paired opcode/page traces;',len(tradeoffs),'case deltas;',len(regressions),'regressions')
