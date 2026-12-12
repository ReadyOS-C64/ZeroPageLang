import json,subprocess,sys
from pathlib import Path
from audit import bind
w=Path('build/opt-after/round200');old=json.loads(Path('build/opt-after/round198/calls/zeropage-builds.json').read_text());new=json.loads((w/'calls/zeropage-builds.json').read_text());a=next(r for r in old if r['compiler']=='zeropage-static'and r['workload']=='nested');b=next(r for r in new if r['compiler']=='zeropage-static'and r['workload']=='nested');r,files=bind('nested-static',Path(a['source']),[Path(a['artifact']),Path(b['artifact'])],w/'bisim')
text=' '.join(map(str,[*r['entry'],2,len(r['spans']),len(r['pairs']),len(r['erased']),len(r['events']),len(r['typed_cells'])]))+'\n'
for kind in('spans','pairs','erased','events'):text+=''.join(' '.join(map(str,row))+'\n'for row in r[kind])
text+=''.join(' '.join(map(str,[*c['addresses'],c['width'],int(c['virtual'])]))+'\n'for c in r['typed_cells'])
plan=w/'bisim/nested-static.txt';plan.write_text(text);q=subprocess.run([str(w/'bisim/compare'),a['artifact'],b['artifact'],str(plan)],capture_output=True,text=True);log=w/'bisim/nested-static-run.log';log.write_text(q.stdout+q.stderr);q.check_returncode();print(q.stdout,end='')
