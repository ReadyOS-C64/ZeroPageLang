import json,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from optimization_report import digest
w=Path('build/opt-after/round200');out=w/'bisim';target=out/'negatives';target.mkdir(exist_ok=True);rows=[];files=[Path(__file__),out/'compare.cpp',out/'compare'];name='zeropage-masked-static-leaf';cert=json.loads((out/(name+'-certificate.json')).read_text());images=list(map(Path,cert['images']));plan=out/(name+'.txt')
def run(label,path=plan,option=None,expected=None):
 q=subprocess.run([str(out/'compare'),*map(str,images),str(path)]+([option]if option else[]),capture_output=True,text=True);log=target/(label+'.log');log.write_text(q.stdout+q.stderr);assert q.returncode!=0,(label,q.stdout)
 if expected:assert expected in q.stderr,(label,q.stderr)
 rows.append(dict(label=label,rejected=True,returncode=q.returncode));files.extend([path,log]);return q
run('missing-free-cell-lifetime',option='no-lifetime')
run('extra-real-PHA-PLA',option='extra-stack',expected='raw CPU equal=1')
lines=plan.read_text().splitlines();header=list(map(int,lines[0].split()));ns,np,ne,nv,nc=header[3:];at=1+ns+np
bad=lines.copy();header[5]=0;bad[0]=' '.join(map(str,header));del bad[at:at+ne];p=target/'missing-erased-call.txt';p.write_text('\n'.join(bad)+'\n');run('missing-erased-call',p)
h=list(map(int,lines[0].split()));start=1+h[3]+h[4]+h[5];cell=next(i for i,c in enumerate(cert['typed_cells'])if c['label']=='workload_step_input');event=next(i for i,e in enumerate(cert['events'])if e[7]==cell and e[8]==1);bad=lines.copy();values=bad[start+event].split();assert values[3]=='1';values[3]='2';bad[start+event]=' '.join(values);p=target/'wrong-unread-formal-high-register.txt';p.write_text('\n'.join(bad)+'\n');run('wrong-unread-formal-high-register',p)
files.extend([plan,*images,out/(name+'-certificate.json')]);(target/'proof.json').write_text(json.dumps(dict(status='green',negative_cases=len(rows),rows=rows,method='Actual instruction pairing rejects a missing erased-call binding, missing exact free-cell lifetime, a wrong actual register for a full formal high publication, and a real injected PHA/PLA pair preserving raw CPU but producing unrelated hardware events. No blanket hardware/register/source mask.',sha256={str(p):digest(p)for p in files}),indent=2)+'\n');print(len(rows),'runtime negatives rejected')
