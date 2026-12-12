"""Fresh full-app drawBoard inputs from R224/R228; ordinary actual callers."""
import json,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from run_call_calibration import sha
from call_calibration_measure import labels
w=Path('build/opt-after/round233');native=Path('build/opt-after/round224/native');plan=Path('build/opt-after/round224/drawBoard.plan');rows={};results={}
old,new=[w/'applications'/('tictactoe_idiomatic-'+p+'.prg')for p in('before','after')]
for phase,image in [('before',old),('after',new)]:
 q=subprocess.run([str(native),str(image),str(plan),str(w/('renderer-'+phase+'.jsonl'))],capture_output=True,text=True);(w/('renderer-'+phase+'.log')).write_text(q.stdout+q.stderr);q.check_returncode();results[phase]=json.loads(q.stdout);rows[phase]=[json.loads(l)for l in(w/('renderer-'+phase+'.jsonl')).read_text().splitlines()];assert len(rows[phase])==4608
historical=[json.loads(l)for l in Path('build/opt-after/round228/after-renderer-cases.jsonl').read_text().splitlines()];assert rows['before']==historical
cases=[]
for a,b in zip(rows['before'],rows['after'],strict=True):
 for key in('case','board','cursor','p','sp','additional_hardware_peak'):assert a[key]==b[key]
 cases.append(dict(case=a['case'],before=a['body_cycles_including_RTS'],after=b['body_cycles_including_RTS'],delta=b['body_cycles_including_RTS']-a['body_cycles_including_RTS']))
assert set(c['delta']for c in cases)=={-918}
files=[Path(__file__),native,Path('build/opt-after/round224/native.cpp'),plan,old,new,*[w/('renderer-'+p+s)for p in('before','after')for s in('.jsonl','.log')]]
summary=dict(status='green',cases=4608,cycles_before=sum(c['before']for c in cases),cycles_after=sum(c['after']for c in cases),minimum_case_delta=-918,maximum_case_delta=-918,regressions=0,results=results,per_case=cases,hardware_additional_bytes=[7,7],prg_bytes=[old.stat().st_size,new.stat().st_size],method='Fresh same4608 actual full-app drawBoard calls through original source drawCell/pixelOffset and all owned byte/word/Board-pointer parameters. Independent board/color oracle,162 ordered writes/case,readonly original Board/cursor/all actual JSR/RTS/frame words,screen214..624,fullsource invalidCell/cursor grids and seven-byte additional HW peak. Original R224 native runner/plan unchanged. Function entry through RTS timing excludes12 external harness cycles. Baseline exactly reproduces R228 saved per-case body times. This is renderer timing, not all interactive application time.',sha256={str(p):sha(p)for p in files})
(w/'renderer-proof.json').write_text(json.dumps(summary,indent=2)+'\n');print({k:v for k,v in summary.items()if k not in('per_case','sha256','results','method')},flush=True)
