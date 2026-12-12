"""Retain actual read protocols, full words, and side-effecting device reads."""
import json,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from optimization_report import digest
w=Path('build/opt-after/round196');n=w/'native';out=w/'runtime-negatives';out.mkdir(exist_ok=True);rows=[];files=[Path(__file__),n/'compare-constants',n/'compare-constants.cpp']
source=n/'zeropage-masked-static.txt';images=[w/'masked-before/static/workload.prg',w/'masked-after/static/workload.prg'];lines=source.read_text().splitlines()
for mutation in ('missing-new-read','wrong-full-high-snapshot'):
 bad=lines.copy()
 if mutation=='missing-new-read':
  at=next(i for i,l in enumerate(bad)if l.startswith('READS '));count=int(bad[at].split()[1]);row=next(i for i in range(at+1,at+1+count)if bad[i].split()[0]=='1');bad[at]='READS '+str(count-1);del bad[row]
 else:
  h=list(map(int,bad[0].split()));i=1+h[13]
  for _ in range(h[14]):i+=1+int(bad[i].split()[-1])
  counts=list(map(int,bad[i].split()));i+=1;cells=[bad[i+k].split()for k in range(counts[0])];i+=counts[0];cell=next(k for k,c in enumerate(cells)if c[-1]=='workload_step_input');row=next(k for k in range(i,i+counts[1])if bad[k].split()[0]=='1'and int(bad[k].split()[2])==cell and bad[k].split()[3]=='1');parts=bad[row].split();assert parts[4]=='1';parts[4]='2';bad[row]=' '.join(parts)
 plan=out/(mutation+'.txt');plan.write_text('\n'.join(bad)+'\n');q=subprocess.run([str(n/'compare-constants'),*map(str,images),str(plan)],capture_output=True,text=True);log=plan.with_suffix('.log');log.write_text(q.stdout+q.stderr);assert q.returncode!=0,(mutation,q.stdout);rows.append(dict(mutation=mutation,rejected=True,returncode=q.returncode));files.extend([plan,log])
q=subprocess.run([str(w/'primitive-check'),str(w/'primitive/plan.txt'),'drop-device-read'],capture_output=True,text=True);log=out/'drop-device-read.log';log.write_text(q.stdout+q.stderr);assert q.returncode==5 and 'ordered data reads mismatch'in q.stderr;rows.append(dict(mutation='deleted-unused-read-to-clear-device-access',rejected=True,raw_cpu_equal=True));files.extend([source,*images,w/'primitive-check',w/'primitive/plan.txt',log])
(out/'proof.json').write_text(json.dumps(dict(status='green',negative_cases=len(rows),rows=rows,method='Unchanged strong source engine rejects missing new physical read points and corrupt full-word high snapshots despite low-only physical use. A real omitted MMIO read leaves final raw CPU equal yet the independent read-to-clear event/device-state checker rejects it.',sha256={str(p):digest(p)for p in files}),indent=2)+'\n');print(len(rows),'runtime negatives rejected')
