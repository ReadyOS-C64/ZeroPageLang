import json,subprocess,sys
from pathlib import Path
from audit import bind
sys.path.insert(0,'scripts');from optimization_report import digest
w=Path('build/opt-after/round200');base=Path('build/opt-after/round198');out=w/'bisim';rows=[];files=[Path(__file__),out/'audit.py',out/'compare.cpp',out/'compare',out/'build.log'];unchanged=[]
for group in('calls/zeropage-builds.json','controls-after-builds.json','expressions-after/expression-builds.json','xor-after/xor-builds.json','masked-after/masked-builds.json'):
 files.extend([base/group,w/group]);old=json.loads((base/group).read_text());new=json.loads((w/group).read_text())
 for a,b in zip(old,new,strict=True):
  assert(a['compiler'],a['workload'],a['source_sha256'])==(b['compiler'],b['workload'],b['source_sha256'])
  images=[Path(a['artifact']),Path(b['artifact'])]
  if images[0].read_bytes()==images[1].read_bytes():
   for ext in('','.asm','.labels'):assert Path(str(images[0])+ext).read_bytes()==Path(str(images[1])+ext).read_bytes();files.extend([Path(str(p)+ext)for p in images])
   unchanged.append(dict(profile=a['compiler'],workload=a['workload'],prg_sha256=digest(images[0])));continue
  name=a['compiler']+'-'+a['workload'];r,more=bind(name,Path(a['source']),images,out);files+=more
  mode={'leaf':1,'nested':2,'xor':18}[a['workload']];text=' '.join(map(str,[*r['entry'],mode,len(r['spans']),len(r['pairs']),len(r['erased']),len(r['events']),len(r['typed_cells'])]))+'\n'
  for kind in('spans','pairs','erased','events'):text+=''.join(' '.join(map(str,row))+'\n'for row in r[kind])
  text+=''.join(' '.join(map(str,[*c['addresses'],c['width'],int(c['virtual'])]))+'\n'for c in r['typed_cells']);plan=out/(name+'.txt');plan.write_text(text);q=subprocess.run([str(out/'compare'),*map(str,images),str(plan)],capture_output=True,text=True);log=out/(name+'-run.log');log.write_text(q.stdout+q.stderr);assert q.returncode==0,(name,q.returncode,q.stderr);observed=json.loads(q.stdout);assert observed['cases']==69632;rows.append(dict(profile=a['compiler'],workload=a['workload'],source=a['source'],observed=observed,certificate=str(out/(name+'-certificate.json'))));files.extend([plan,log,*[Path(str(p)+ext)for p in images for ext in('','.asm','.labels','.zpmap.json')]]);print(name,observed,flush=True)
assert len(rows)==7 and len(unchanged)==13
(out/'profiles.json').write_text(json.dumps(dict(status='green',fresh_paired_cases=sum(r['observed']['cases']for r in rows),rows=rows,unchanged=unchanged,method='Every retained machine instruction pairs under an independently bound exact inline transformation. A/X/Y/P agree before each instruction; SP differs only by the single certified active erased two-byte return frame. All actual data read/write events and every unrelated hardware event remain. Each erased real JSR/RTS is individually executed/validated; exactly its return cells may differ until real overwrites, while common unused free-SP dummy reads retain events. Complete typed word snapshots at logical/real calls and actual byte-register publications remain checked. Seven changed source domains cover all word seeds/count1 plus16 edges/all counts, four rotating SP contexts. Independent leaf/nested/XOR integer oracles remain separate. Thirteen unchanged current profiles retain exact PRG/assembly/labels and do not inflate fresh source counts.',sha256={str(p):digest(p)for p in files}),indent=2)+'\n')
