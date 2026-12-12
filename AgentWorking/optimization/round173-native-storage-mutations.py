"""Reject wrong logical assignments and false allocation deletions independently."""
import json,re,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from optimization_report import digest
from allocation import audit
w=Path('build/opt-after/round173');n=w/'native';p=n/'storage-mutations';p.mkdir(exist_ok=True);name='primary-zeropage-static-nested';manifest=n/(name+'-assignments.json');m=json.loads(manifest.read_text());plan=n/(name+'.txt');images=[Path('build/opt-after/round172/calls/artifacts/zeropage-static/nested/workload.prg'),w/'calls/artifacts/zeropage-static/nested/workload.prg'];files=[Path(__file__),n/'allocation.py',n/'compare.cpp',n/'compare',manifest,plan,*images];rows=[]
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
texts=[Path(str(image)+'.asm').read_text() for image in images];labels=[{m[2]:int(m[1],16) for l in Path(str(image)+'.labels').read_text().splitlines() if(m:=re.fullmatch(r'al ([0-9a-fA-F]+) \.(.+)',l))} for image in images];maps=[json.loads(Path(str(image)+'.zpmap.json').read_text()) for image in images];assert audit(texts,labels,maps)['reclaimed_bytes']==6
for kind in('wrong-width','missing-elision-record','lost-live-storage'):
 mutant=list(texts)
 if kind=='wrong-width':needle='label=workload_mix_adjusted width=2';assert needle in mutant[1];mutant[1]=mutant[1].replace(needle,needle[:-1]+'1')
 elif kind=='missing-elision-record':mutant[1]=re.sub(r'(?m)^.*zeropage_elided_static_local owner=workload_mix .*\n','',mutant[1])
 else:needle='workload_mix_word:\n    .word 0';assert needle in mutant[1];mutant[1]=mutant[1].replace(needle,'workload_mix_word:\n    ; corrupted live allocation')
 bad=p/(kind+'.asm');bad.write_text(mutant[1]);detected=False
 try:audit(mutant,labels,maps)
 except AssertionError:detected=True
 assert detected,kind;files.append(bad);rows.append(dict(name=kind,detected=True,independent_allocation_audit=True))
(p/'proof.json').write_text(json.dumps(dict(status='green',mutation_cases=len(rows),rows=rows,method='Two native plan corruptions must fail ordered source assignments while the unchanged images retain equal final result, AXYP, generic JSR/RTS state and I/O. Three independent structural corruptions must reject the width, missing allocation identity and deletion of a retained live word. These are negative evidence, not positive paired input counts.',sha256={str(f):digest(f) for f in files}),indent=2)+'\n');print('five storage/assignment mutations detected')
