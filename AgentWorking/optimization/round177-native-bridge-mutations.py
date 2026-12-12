import json,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts')
from optimization_report import digest
n=Path(__file__).parent;p=n/'bridge-mutations';p.mkdir(exist_ok=True)
plan=n/'public-shift-stack-0.txt';lines=plan.read_text().splitlines();assert lines[-3]=='2'
images=[Path('build/opt-after/round177/public/public-stack-'+phase+'.prg')for phase in('before','after')]
files=[Path(__file__),plan,n/'compare-public.cpp',n/'compare-public',*images];rows=[]
for name,tail in [('missing-owned-link',['0']),('wrong-frame-index',['2',lines[-2].rsplit(' ',1)[0]+' 1',lines[-1]])]:
 bad=p/(name+'.txt');bad.write_text('\n'.join(lines[:-3]+tail)+'\n')
 q=subprocess.run([str(n/'compare-public'),*map(str,images),str(bad)],capture_output=True,text=True)
 log=p/(name+'.log');log.write_text(q.stdout+q.stderr)
 assert q.returncode==(5 if name=='missing-owned-link' else 4),(name,q.returncode,q.stderr)
 if name=='missing-owned-link':assert 'execution guard' in q.stderr
 files.extend((bad,log));rows.append(dict(name=name,detected=True,exit_code=q.returncode))
(p/'proof.json').write_text(json.dumps(dict(status='green',mutation_cases=len(rows),rows=rows,method='Removing the independently certified saved-FP bridge ownership descriptor rejects actual arena writes. A nonexistent source-frame index is rejected while reading the plan. No new range mask or fallback is allowed.',sha256={str(f):digest(f) for f in files}),indent=2)+'\n')
print('bridge ownership corruptions rejected')
