"""Runtime source identities, complete highs and unchanged physical stack."""
import json,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from optimization_report import digest
w=Path('build/opt-after/round204');out=w/'proof';folder=out/'zeropage-xor-addition-static';cert=json.loads((folder/'certificate.json').read_text());plan=folder/'plan.txt';lines=plan.read_text().splitlines();images=cert['images'];rows=[];files=[Path(__file__),out/'compare.cpp',out/'compare',plan,folder/'certificate.json']
def run(name,bad=None,extra=False):
 path=out/(name+'.txt')if bad is not None else plan
 if bad is not None:path.write_text('\n'.join(bad)+'\n')
 q=subprocess.run([str(out/'compare'),*images,str(path)]+(['extra-stack']if extra else[]),capture_output=True,text=True);log=out/(name+'.log');log.write_text(q.stdout+q.stderr);assert q.returncode!=0,(name,q.stdout)
 if extra:assert 'raw CPU equal=1'in q.stderr
 rows.append(dict(name=name,rejected=True,returncode=q.returncode));files.extend([path,log])
run('extra-physical-stack',extra=True)
header=list(map(int,lines[0].split()));at=1+header[-2];meta=list(map(int,lines[at].split()));cellstart=at+1;markerstart=cellstart+meta[0];ci={c['name']:i for i,c in enumerate(cert['cells'])};event=next(i for i in range(markerstart,markerstart+meta[1])if (v:=lines[i].split())[0]=='1'and int(v[2])==ci['workload_step_input']and v[3]=='1');bad=lines.copy();v=bad[event].split();assert v[4]=='1';v[4]='2';bad[event]=' '.join(v);run('wrong-formal-high-register',bad)
bad=lines.copy();meta2=meta.copy();meta2[1]-=1;bad[at]=' '.join(map(str,meta2));del bad[event];run('missing-formal-high-publication',bad)
readat=next(i for i,s in enumerate(lines)if s.startswith('READS '));count=int(lines[readat].split()[1]);event=next(i for i in range(readat+1,readat+1+count)if (v:=lines[i].split())[0]=='1'and int(v[2])==ci['workload_step_changed']);bad=lines.copy();v=bad[event].split();v[2]=str(ci['workload_step_input']);bad[event]=' '.join(v);run('wrong-logical-formal-same-value',bad)
bad=lines.copy();event=next(i for i in range(readat+1,readat+1+count)if (v:=lines[i].split())[0]=='1'and int(v[2])==ci['workload_step_changed']);v=bad[event].split();v[3]='1';bad[event]=' '.join(v);run('wrong-retained-word-read-byte',bad)
at=next(i for i,s in enumerate(lines)if s.startswith('LBOUND '));count=int(lines[at].split()[1]);event=next(i for i in range(at+1,at+1+count)if lines[i].split()[0]=='1');bad=lines.copy();bad[at]='LBOUND '+str(count-1);del bad[event];run('missing-logical-word-boundary',bad)
(out/'negative-proof.json').write_text(json.dumps(dict(status='green',negative_cases=len(rows),rows=rows,method='Actual Peddle execution rejects wrong logical formal even with identical numeric bytes/result, wrong actual unread high register, omitted high publication, wrong retained word read byte, omitted complete logical boundary and real extra PHA/PLA preserving raw CPU. Hardware and raw physical/root CPU remain exact with no masks.',sha256={str(p):digest(p)for p in files}),indent=2)+'\n');print(len(rows),'runtime negatives green')
