"""Actual-source and hardware negative controls for staged cleanup proof."""
import json,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from optimization_report import digest
w=Path('build/opt-after/round201');out=w/'proof';cert=json.loads((out/'certificate.json').read_text());images=cert['images'];plan=out/'nested.txt';lines=plan.read_text().splitlines();rows=[];files=[Path(__file__),plan,out/'compare.cpp',out/'compare']
def run(name,data=None,extra=False):
 path=out/(name+'.txt')if data is not None else plan
 if data is not None:path.write_text('\n'.join(data)+'\n')
 q=subprocess.run([str(out/'compare'),*images,str(path)]+(['extra-stack']if extra else[]),capture_output=True,text=True);log=out/(name+'.log');log.write_text(q.stdout+q.stderr);assert q.returncode!=0,(name,q.stdout)
 if extra:assert 'raw CPU equal=1'in q.stderr
 rows.append(dict(name=name,rejected=True,returncode=q.returncode));files.extend([path,log])
run('extra-physical-stack',extra=True)
at=next(i for i,s in enumerate(lines)if s.startswith('GREADS '));bad=lines.copy();count=int(bad[at].split()[1]);assert count==1;bad[at]='GREADS 0';del bad[at+1:at+2];run('missing-actual-register-read',bad)
bad=lines.copy();values=bad[at+1].split();assert values[2]=='0';values[2]='2';bad[at+1]=' '.join(values);run('wrong-actual-register-read',bad)
at=next(i for i,s in enumerate(lines)if s.startswith('LBOUND '));bad=lines.copy();count=int(bad[at].split()[1]);i=next(i for i in range(at+1,at+1+count)if bad[i].split()[0]=='1');bad[at]='LBOUND '+str(count-1);del bad[i];run('missing-logical-word-boundary',bad)
# Full unread formal high publication must come from actual X, never a shadow.
header=list(map(int,lines[0].split()));first=1+header[-2];meta=list(map(int,lines[first].split()));cellstart=first+1;markstart=cellstart+meta[0];ci=next(i for i,c in enumerate(cert['cells'])if c['name']=='workload_mix_salt');event=next(j for j in range(markstart,markstart+meta[1])if (v:=lines[j].split())[0]=='1'and int(v[2])==ci and v[3]=='1');bad=lines.copy();v=bad[event].split();assert v[4]=='1';v[4]='2';bad[event]=' '.join(v);run('wrong-unread-formal-high',bad)
(out/'negatives.json').write_text(json.dumps(dict(status='green',negative_cases=len(rows),rows=rows,method='Reject omitted/wrong actual register replacement, omitted logical word snapshot, wrong actual unread formal high, and an injected real PHA/PLA pair preserving raw CPU. Every hardware event remains compared; no lifetime mask is introduced.',sha256={str(p):digest(p)for p in files}),indent=2)+'\n');print(len(rows),'runtime negatives green')
