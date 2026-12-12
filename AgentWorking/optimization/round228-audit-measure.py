import json,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from run_call_calibration import sha
from call_calibration_measure import labels
w=Path('build/opt-after/round228');old=Path('build/opt-after/round227/applications/tictactoe.prg');new=w/'applications/tictactoe.prg';native=Path('build/opt-after/round224/native');plan=Path('build/opt-after/round224/drawBoard.plan')
oldlab,newlab=[labels(Path(str(p)+'.labels'))for p in(old,new)];shift={n:(v,newlab[n])for n,v in oldlab.items()if n in newlab and v!=newlab[n]};assert set(oldlab)==set(newlab)
assert old.stat().st_size==new.stat().st_size==7677
before,after=[json.loads(Path(str(p)+'.zpmap.json').read_text())for p in(old,new)]
for m in(before,after):m['prg'].pop('path')
sections=[(a,b)for a,b in zip(before['sections'],after['sections'],strict=True)if a!=b];assert not sections
assert before['sections']==after['sections']
phases={}
for phase,artifact in [('before',old),('after',new)]:
 q=subprocess.run([str(native),str(artifact),str(plan),str(w/(phase+'-renderer-cases.jsonl'))],capture_output=True,text=True);(w/(phase+'-renderer.log')).write_text(q.stdout+q.stderr);q.check_returncode();phases[phase]=json.loads(q.stdout)
rows=[[json.loads(line)for line in(w/(phase+'-renderer-cases.jsonl')).read_text().splitlines()]for phase in('before','after')];assert len(rows[0])==len(rows[1])==4608
comparisons=[]
for a,b in zip(*rows,strict=True):
 for k in('case','board','cursor','p','sp','additional_hardware_peak'):assert a[k]==b[k]
 comparisons.append(dict(case=a['case'],before=a['body_cycles_including_RTS'],after=b['body_cycles_including_RTS'],delta=b['body_cycles_including_RTS']-a['body_cycles_including_RTS']))
assert max(r['delta']for r in comparisons)<0
baseline=[json.loads(line)for line in Path('build/opt-after/round224/renderer-cases.jsonl').read_text().splitlines()];assert rows[0]==baseline
summary=dict(status='green',compiler_sha256=sha(w/'zp64c-after'),prg_before=old.stat().st_size,prg_after=new.stat().st_size,phases=phases,cases=4608,cycles_before=sum(r['before']for r in comparisons),cycles_after=sum(r['after']for r in comparisons),cycle_delta=sum(r['delta']for r in comparisons),minimum_case_delta=min(r['delta']for r in comparisons),maximum_case_delta=max(r['delta']for r in comparisons),regressions=sum(r['delta']>0 for r in comparisons),following_source_data_labels_exact=True,changed_labels=shift,changed_code_section=sections,full_application_timing=False)
files=[Path(__file__),old,new,native,plan,w/'zp64c-after',*[w/(phase+suf)for phase in('before','after')for suf in('-renderer-cases.jsonl','-renderer.log')],*[Path(str(p)+suffix)for p in(old,new)for suffix in('.asm','.labels','.zpmap.json')]];summary['sha256']={str(p):sha(p)for p in files};(w/'renderer-comparison.json').write_text(json.dumps(summary,indent=2)+'\n');print({k:v for k,v in summary.items()if k not in('phases','changed_labels','changed_code_section','sha256')})
