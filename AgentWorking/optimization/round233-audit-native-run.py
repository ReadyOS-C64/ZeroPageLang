"""Actual full application images: isolated leaf ABI plus original main startup."""
import json,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from run_call_calibration import sha
from call_calibration_measure import labels
w=Path('build/opt-after/round233');rows=[]
for name in ('idiomatic','original'):
 old,new=[w/'applications'/('tictactoe_'+name+'-'+p+'.prg')for p in('before','after')];labs=[labels(Path(str(p)+'.labels'))for p in(old,new)];maps=[json.load(open(str(p)+'.zpmap.json'))for p in(old,new)];inventory=json.load(open(w/('source-inventory-'+name+'.json')));functions={f['name']:f for f in inventory['functions']};parts=[]
 for phase in range(2):
  code=[(s['start'],s['end'])for s in maps[phase]['sections']if s['kind']=='code'and s['start']is not None];code.append((labs[phase]['clearScreen'],labs[phase]['zeropage_math_tmp']));parts.extend([str(len(code)),*[f'{lo} {hi}'for lo,hi in code]])
 params=[]
 for name_ in ('pixelOffset','glyphFilled','glyphColor','moveCursor','firstPreferredEmpty','main'):
  f=functions[name_];assert labs[0][name_]==labs[1][name_];parts.append(f'{labs[0][name_]} {len(f["params"])}');fields=[]
  for param in f['params']:
   width=2 if next(iter(param['ty']))in('pointer','u16','usize')else 1;label=name_+'_'+param['name'];assert labs[0][label]==labs[1][label];own=next(s for s in maps[0]['sections']if s['owner']=='function:'+name_ and s['kind']=='static_frame');assert own['start']<=labs[0][label]and labs[0][label]+width<=own['end'];parts.append(f'{labs[0][label]} {width}');fields.append(dict(name=param['name'],type=param['ty'],width=width,address=labs[0][label]))
  params.append(dict(function=name_,parameters=fields))
 plan=w/('native-'+name+'.plan');plan.write_text('\n'.join(parts)+'\n');q=subprocess.run([str(w/'native'),str(old),str(new),str(plan),str(w/('kernel-cycles-'+name+'.csv'))],capture_output=True,text=True);log=w/('native-'+name+'.log');log.write_text(q.stdout+q.stderr);q.check_returncode();result=json.loads(q.stdout);assert result['status']=='green'and result['pairs']==1376288 and result['main_startup_cases']==32
 rows.append(dict(name=name,result=result,parameters=params,plan=str(plan),log=str(log)));print(name,result,flush=True)
files=[Path(__file__),w/'native',w/'native.cpp',w/'native-build.log',w/'application-builds.json',*[w/('kernel-cycles-'+n+'.csv')for n in('idiomatic','original')],*[w/('source-inventory-'+n+'.json')for n in('idiomatic','original')],*[Path(r[k])for r in rows for k in('plan','log')],*[p for p in(w/'applications').iterdir()if p.is_file()]]
(w/'native-proof.json').write_text(json.dumps(dict(status='green',rows=rows,method='Normal complete original application images and actual CLI AST/source frame parameters. Additional isolated original pixelOffset leaf JSR/RTS proof: all65536basewords×17selector edges plus16word edges×all256selectors×64binary/decimal raw status contexts. This is explicitly an isolated ABI harness, not a full-program input domain claim. Independent binary whole-domain word delta oracle. Every pair matches rawAXYP/SP/PC, hardware peak/fullHWpage, ALL ordered source/hardware writes and IO read events. Per-phase actual code intervals; actual JSR/RTS return slots/SP verified; no code writes. Separately32 complete original main startup executions per app through first actual GETIN with no source/CPU substitution. Short-case leaf regressions retained; sums of isolated QA cycles are not application performance. Renderer and normalIRQVICE supply independent original caller/application checks.',sha256={str(p):sha(p)for p in files}),indent=2)+'\n')
