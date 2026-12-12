"""Fresh unchanged public controls for the extended native engine."""
import json,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from optimization_report import digest
w=Path('build/opt-after/round188');n=w/'native';out=n/'verifier-controls';out.mkdir(exist_ok=True);rows=[];files=[Path(__file__),n/'compare-public.cpp',n/'compare-public',n/'build-public-provenance.json']
for name,stem in [('public-shift-static-0','public-static'),('word_bounded-shift-stack-252','word_bounded-stack')]:
 plan=n/(name+'.txt');images=[w/'public'/(stem+'-'+phase+'.prg')for phase in('before','after')];assert images[0].read_bytes()==images[1].read_bytes()and 'READS 'not in plan.read_text()
 q=subprocess.run([str(n/'compare-public'),*map(str,images),str(plan)],capture_output=True,text=True);log=out/(name+'.log');log.write_text(q.stdout+q.stderr);assert q.returncode==0,q.stderr;r=json.loads(q.stdout);assert r['cases']==65536 and r['gain_range']==[0,0];rows.append(dict(name=name,observed=r));files.extend([plan,log,*images])
report=dict(status='green',paired_replays=sum(r['observed']['cases']for r in rows),rows=rows,method='Additional fresh positive engine-compatibility replays of two unchanged public protocols: ordinary static exported entry and a word-bounded public kernel through a software-stack bridge at the252-byte exact-fit prefix. No READS extension is present. Full source/raw CPU/all256 hardware bytes and ordered stack-bus trace remain checked. These repeat already covered source/input domains and are not added to distinct coverage or optimization gains.',sha256={str(p):digest(p)for p in files})
(out/'proof.json').write_text(json.dumps(report,indent=2)+'\n');archive=Path('AgentWorking/optimization/round188-verifier-controls.json');text=json.dumps(report,indent=2)+'\n'
if archive.exists():assert archive.read_text()==text
else:archive.write_text(text)
print(report['paired_replays'],'unchanged public full-hardware verifier replays passed')
