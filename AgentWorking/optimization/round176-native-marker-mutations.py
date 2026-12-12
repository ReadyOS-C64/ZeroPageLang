"""Reject wrong logical assignments and false allocation deletions independently."""
import json,re,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from optimization_report import digest
from allocation import audit
w=Path('build/opt-after/round176');n=w/'native';p=n/'storage-mutations';p.mkdir(exist_ok=True);name='primary-zeropage-static-nested';manifest=n/(name+'-assignments.json');m=json.loads(manifest.read_text());plan=n/(name+'.txt');images=[Path('build/opt-after/round175/calls/artifacts/zeropage-static/nested/workload.prg'),w/'calls/artifacts/zeropage-static/nested/workload.prg'];files=[Path(__file__),n/'allocation.py',n/'compare.cpp',n/'compare',manifest,plan,*images];rows=[]
lines=plan.read_text().splitlines();head=list(map(int,lines[0].split()));countline=1+head[13]
for _ in range(head[14]):countline+=1+int(lines[countline].split()[-1])
counts=list(map(int,lines[countline].split()));start=countline+1+counts[0];target=next(i for i,r in enumerate(m['markers']) if r[0]==1 and m['cells'][r[2]]['name']=='workload_mix_adjusted' and r[3]==0)
for kind in('wrong-register','missing-assignment'):
 mutated=list(lines);numbers=list(counts)
 if kind=='wrong-register':v=mutated[start+target].split();assert v[4]=='0';v[4]='1';mutated[start+target]=' '.join(v)
 else:del mutated[start+target];numbers[1]-=1;mutated[countline]=' '.join(map(str,numbers))
 bad=p/(kind+'.txt');bad.write_text('\n'.join(mutated)+'\n');q=subprocess.run([str(n/'compare'),*map(str,images),str(bad)],capture_output=True,text=True);log=p/(kind+'.log');log.write_text(q.stdout+q.stderr);assert q.returncode==5 and 'assignments_equal=0 calls_equal=1 bus_equal=1' in q.stderr,q.stderr
 for reg in('A','X','Y','P'):
  a,b=map(int,re.search(reg+r'=(\d+)/(\d+)',q.stderr).groups());assert a==b
 a,b=map(int,re.search(r'result=(\d+) expected=(\d+)',q.stderr).groups());assert a==b
 files.extend((bad,log));rows.append(dict(name=kind,detected=True,final_result_registers_calls_and_io_equal=True))
(p/'proof.json').write_text(json.dumps(dict(status='green',mutation_cases=len(rows),rows=rows,method='Corrupt or omit a typed static virtual assignment in the actually optimized nested image plan. Native execution must reject source assignments while final AXYP, generic call states, I/O and the result oracle still agree. No CPU image is changed by these negative tests.',sha256={str(f):digest(f) for f in files}),indent=2)+'\n');print('two source assignment corruptions detected with equal raw ABI/result')
