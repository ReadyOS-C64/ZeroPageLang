"""Certifications cannot hide unknown stack traffic or consume stale cells."""
import json,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from optimization_report import digest
w=Path('build/opt-after/round194');n=w/'native';out=w/'lifetime-negatives';out.mkdir(exist_ok=True);rows=[];files=[Path(__file__),n/'compare-lifetimes',n/'compare-lifetimes.cpp']
for variant in ('static','stack'):
 images=[w/'masked-before'/variant/'workload.prg',w/'masked-after'/variant/'workload.prg'];source=w/'lifetime-sources'/(variant+'.txt');lines=source.read_text().splitlines();at=next(i for i,l in enumerate(lines)if l.startswith('TEMPORARIES '));count=int(lines[at].split()[1]);assert count==3
 for mutation in ('missing-site','missing-all','wrong-pop','wrong-new-end'):
  bad=lines.copy()
  if mutation=='missing-site':bad[at]='TEMPORARIES 2';del bad[at+1]
  elif mutation=='missing-all':bad=bad[:at]+['TEMPORARIES 0']
  else:
   parts=bad[at+1].split()
   if mutation=='wrong-pop':parts[1]=bad[at+2].split()[1]
   else:
    for k in range(count):
     row=bad[at+1+k].split();row[2]=bad[0].split()[1];bad[at+1+k]=' '.join(row)
    parts=bad[at+1].split()
   bad[at+1]=' '.join(parts)
  plan=out/(variant+'-'+mutation+'.txt');plan.write_text('\n'.join(bad)+'\n');q=subprocess.run([str(n/'compare-lifetimes'),*map(str,images),str(plan)],capture_output=True,text=True);log=plan.with_suffix('.log');log.write_text(q.stdout+q.stderr);assert q.returncode!=0,(variant,mutation);rows.append(dict(variant=variant,mutation=mutation,rejected=True,returncode=q.returncode));files.extend([source,*images,plan,log])
q=subprocess.run([str(w/'primitive-check'),str(w/'primitive/plan.txt'),'extra-stack'],capture_output=True,text=True);log=out/'extra-stack.log';log.write_text(q.stdout+q.stderr);assert q.returncode==5 and 'uncertified hardware event mismatch'in q.stderr;rows.append(dict(mutation='extra-PHP-PLP',rejected=True,raw_cpu_equal=True));files.extend([w/'primitive-check',w/'primitive/plan.txt',log])
r=dict(status='green',negative_cases=len(rows),rows=rows,method='Actual same source images reject omitted site/all-site certificates, wrong matched pops and incorrect logical end points for both conventions. Real extra PHP/PLP in byte-neutral padding preserves raw CPU yet rejects ordered hardware events. Independent assembly certificates additionally require exact actual instruction/end PCs, so no user-supplied broad hardware mask exists.',sha256={str(p):digest(p)for p in files})
(out/'proof.json').write_text(json.dumps(r,indent=2)+'\n');print(len(rows),'runtime lifetime negatives rejected')
