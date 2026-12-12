import collections,json,re,sys
from pathlib import Path
sys.path.insert(0,'scripts');from optimization_report import digest
from call_calibration_protocol import cases as word_cases
sys.path.insert(0,'build/opt-after/round198');from impact_common import trace,LIBRARY,OPCODES
sys.path.insert(0,'build/opt-after/round200/bisim');from audit import labels
sys.path.insert(0,'build/opt-after/round201/proof');from bind import assemble
w=Path('build/opt-after/round211');out=w/'impact';index={};files=[Path(__file__),LIBRARY,Path('build/opt-after/round198/impact_common.py')]
def collect(data,path):
 if isinstance(data,list):
  for d in data:collect(d,path)
 elif isinstance(data,dict):
  if data.get('prg_sha256')and'cases_detail'in data and'metrics'in data:index[data['prg_sha256']]=(data,path)
  else:
   for d in data.values():
    if isinstance(d,(list,dict)):collect(d,path)
for round_ in (151,199,200,201,202,203,204,205,206,207,208,209,210):
 for p in sorted((Path('build/opt-after')/f'round{round_}').rglob('*measurements.json')):collect(json.loads(p.read_text()),p)
newpath=w/'production/profile-measurements.json';files.append(newpath);metrics={(r['compiler'],r['workload']):r for r in json.loads(newpath.read_text())['changed']};rows=[];deltas=0
# These edits contain no branches, indexed or indirect memory instructions.
known={**OPCODES,'sta':{0x8d:(3,4)},'stx':{0x8e:(3,4)},'adc':{0x69:(2,2),0x6d:(3,4)}}
def prepare(images,folder):
 texts=[Path(str(p)+'.asm').read_text()for p in images];lines=[s.splitlines()for s in texts];assert len(lines[0])==len(lines[1]);a=[assemble('impact-'+str(ph),text,images[ph],folder)for ph,text in enumerate(texts)];decoded=[{},{}]
 for i,(x,y)in enumerate(zip(*lines)):
  if x==y:continue
  for ph,line in enumerate((x,y)):
   if not(m:=re.fullmatch(r'\s*([a-z]{3})(?:\s+.*)?',line)):continue
   pc=a[ph]['pc'](i);data=images[ph].read_bytes();origin=int.from_bytes(data[:2],'little');code=data[pc-origin+2];width,cycles=known[m[1]][code];decoded[ph][i]=dict(pc=pc,opcode=code,width=width,cycles=cycles)
 for q in a:files.extend(q['files'])
 return dict(decoded=decoded,labels=[labels(p)for p in images],snapshots=[{},{}])
def account(info,observed):
 expected=collections.Counter();nominal=0
 for ph in(0,1):
  for line,d in info['decoded'][ph].items():
   hits=observed[ph]['site_hits'][line];expected[d['opcode']]+=(1 if ph else-1)*hits;nominal+=(1 if not ph else-1)*hits*d['cycles']
 actual={k:observed[1]['opcodes'].get(k,0)-observed[0]['opcodes'].get(k,0)for k in set(observed[0]['opcodes'])|set(observed[1]['opcodes'])|set(expected)};assert all(v==expected[k]for k,v in actual.items()),actual
 categories={k:observed[1]['categories'].get(k,0)-observed[0]['categories'].get(k,0)for k in set(observed[0]['categories'])|set(observed[1]['categories'])};assert categories.get('other',0)==-nominal and categories.get('branch_base',0)==categories.get('indexed_base',0)==0
 assert observed[1]['cycles']-observed[0]['cycles']==-nominal+categories.get('branch_page',0)+categories.get('indexed_page',0)
 return dict(instruction_cycles_removed=nominal,cycle_deltas=categories,opcode_deltas=actual,all_retained_opcode_frequencies_accounted=True)
factors={('zeropage-static','leaf'):6,('zeropage-default-static','leaf'):14,('zeropage-default-static','nested'):36,('zeropage-xor-addition-static','leaf'):14,('zeropage-masked-static','leaf'):8}
for r in json.loads((w/'production/profile-builds.json').read_text()):
 if not r['changed']:continue
 key=r['compiler'],r['workload'];images=list(map(Path,(r['reference_artifact'],r['artifact'])));old,mp=index[digest(images[0])];new=metrics[key];inputs={c.name:c for c in word_cases(r['workload'])};details=[{c['name']:c for c in m['cases_detail']}for m in(old,new)];assert details[0].keys()==details[1].keys()==inputs.keys();factor=factors[key]
 for name,c in inputs.items():assert details[0][name]['cycles']-details[1][name]['cycles']==factor*c.count;deltas+=1
 folder=out/(r['compiler']+'-'+r['workload']);info=prepare(images,folder);names=list(inputs);selected={names[i]for i in(0,1,2,14,15,31,63,127,len(names)-1)};maximum=[n for n,c in inputs.items()if c.count==255];selected.update((maximum[0],maximum[-1]))
 for name in sorted(selected):
  observed=[trace(p,info,ph,details[ph][name],case=inputs[name])for ph,p in enumerate(images)];impact=account(info,observed);assert impact['instruction_cycles_removed']==factor*inputs[name].count and all(impact['cycle_deltas'].get(k,0)==0 for k in('branch_page','indexed_page'));rows.append(dict(profile=key,case=name,observed=observed,accounting=impact))
 files.append(mp);print(key,len(selected),'paired traces;',factor,'cycles/iteration',flush=True)
# One changed corpus fixture has independent golden hooks and opcode/page replay.
corpus=[json.loads((w/'production'/('corpus-'+phase+'.json')).read_text())for phase in('before','after')];changes=json.loads((w/'production/corpus-changes.json').read_text());assert len(changes)==1
for source in changes:
 pair=[c[source]for c in corpus];images=[Path(r['artifact'])for r in pair];info=prepare(images,out/'corpus');observed=[trace(p,info,ph,pair[ph],host=True)for ph,p in enumerate(images)];impact=account(info,observed);assert pair[0]['cycles']-pair[1]['cycles']==16;print('corpus',source,impact,flush=True);rows.append(dict(source=source,observed=observed,accounting=impact));files.extend([Path(source),*images])
assert deltas==1125
(out/'proof.json').write_text(json.dumps(dict(status='green',paired_traces=len(rows),all_protocol_cases_checked=deltas,rows=rows,method='Actual edited opcode hits explain each changed instruction frequency and total cycles; retained profile branch/indexed page costs exact; the golden corpus program additionally saves two indexed-page cycles through relocation, separately from14 instruction cycles. All1125 changed profile per-case deltas agree with6/14/36/14/8 saved cycles per iteration. Eleven edge/interior/count0/count255 traces per profile, plus the one changed golden-hook corpus program, reproduce actual native metrics and oracle/assertion output. Working data removal is counted separately from instruction bytes. Historical before per-case details transfer only through exact image hashes.',sha256={str(p):digest(p)for p in files}),indent=2)+'\n')
