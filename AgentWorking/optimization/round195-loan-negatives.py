"""Runtime proofs retain full logical words and refuse unknown stack traffic."""
import json,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from optimization_report import digest
w=Path('build/opt-after/round195');n=w/'native';out=w/'loan-negatives';out.mkdir(exist_ok=True);rows=[];files=[Path(__file__),n/'compare-loans',n/'compare-loans.cpp']
name='zeropage-masked-static';images=[w/'masked-before/static/workload.prg',w/'masked-after/static/workload.prg'];source=w/'loans'/(name+'.txt');lines=source.read_text().splitlines();at=next(i for i,l in enumerate(lines)if l.startswith('TEMPORARIES '));ret=next(i for i,l in enumerate(lines)if l.startswith('DEAD_Y_RETURNS '))
for mutation in ('no-hardware-sites','no-dead-Y-returns','wrong-high-snapshot'):
 bad=lines.copy()
 if mutation=='no-hardware-sites':bad=bad[:at]+['TEMPORARIES 0']+bad[ret:]
 elif mutation=='no-dead-Y-returns':bad=bad[:ret]+['DEAD_Y_RETURNS 0']
 else:
  # Complete marker section is header + spans + frames/slots + counts/cells.
  i=1;h=list(map(int,bad[0].split()));i+=h[13]
  for _ in range(h[14]):count=int(bad[i].split()[-1]);i+=1+count
  counts=list(map(int,bad[i].split()));i+=1;cells=[bad[i+k].split()for k in range(counts[0])];i+=counts[0]
  cell=next(k for k,c in enumerate(cells)if c[-1]=='workload_step_input');marker=next(k for k in range(i,i+counts[1])if bad[k].split()[0]=='1'and int(bad[k].split()[2])==cell and bad[k].split()[3]=='1');p=bad[marker].split();assert p[4]=='1';p[4]='2';bad[marker]=' '.join(p)
 plan=out/(mutation+'.txt');plan.write_text('\n'.join(bad)+'\n');q=subprocess.run([str(n/'compare-loans'),*map(str,images),str(plan)],capture_output=True,text=True);log=plan.with_suffix('.log');log.write_text(q.stdout+q.stderr);assert q.returncode!=0,(mutation,q.stdout);rows.append(dict(mutation=mutation,rejected=True,returncode=q.returncode));files.extend([plan,log])
q=subprocess.run([str(w/'primitive-check'),str(w/'primitive/plan.txt'),'extra-stack'],capture_output=True,text=True);log=out/'extra-stack.log';log.write_text(q.stdout+q.stderr);assert q.returncode==5 and 'uncertified hardware event mismatch'in q.stderr;rows.append(dict(mutation='extra-real-PHP-PLP',rejected=True,raw_cpu_equal=True));files.extend([source,*images,w/'primitive-check',w/'primitive/plan.txt',log])
(out/'proof.json').write_text(json.dumps(dict(status='green',negative_cases=len(rows),rows=rows,method='Actual same source images reject omitted hardware lifetime sites and missing precise all-caller-dead return Y certificates. Corrupt even the physically unread formal high snapshot from X to Y: full source protocol rejects despite low-only physical reads. Extra real PHP/PLP in padding preserves raw CPU and still rejects hardware events.',sha256={str(p):digest(p)for p in files}),indent=2)+'\n');print(len(rows),'runtime loan negatives rejected')
