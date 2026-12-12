import json,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from call_calibration_measure import labels
w=Path('build/opt-after/round261');m=json.load(open('build/opt-after/round260/applications/spreadsheet-after.prg.zpmap.json'));labs=labels(w/'before.labels');code=[s for s in m['sections']if s['kind']=='code'];lines=[str(len(code)),*[f"{s['start']} {s['end']}"for s in code]]
for name,params in [('math_divide',['numerator','denominator']),('math_mean',['high','low','count']),('math_negative',['value'])]:
 s=next(s for s in code if s['owner']=='function:'+name);lines+=[' '.join(map(str,[s['start'],s['end'],len(params),*[labs[name+'_'+p]for p in params]]))]
for i in range(2):lines += [f"{labs[f'zeropage_funnel_probe_{i}_start']} {labs[f'zeropage_funnel_probe_{i}_done']}"]
lines += [f"{labs['zeropage_math_tmp']} {labs['zeropage_shift_value']}"]
(w/'native.plan').write_text('\n'.join(lines)+'\n');cmd=['/usr/bin/clang++','-std=c++20','-O2','-Ithird_party/peddle',str(w/'native.cpp'),*[str(Path('third_party/peddle/Peddle')/n)for n in('Peddle.cpp','PeddleDebugger.cpp','PeddleDisassembler.cpp','StrWriter.cpp')],'-o',str(w/'native')];q=subprocess.run(cmd,capture_output=True,text=True);(w/'native-build.log').write_text(q.stdout+q.stderr);q.check_returncode();q=subprocess.run([str(w/'native'),str(w/'before.prg'),str(w/'after.prg'),str(w/'native.plan'),'probe'],capture_output=True,text=True);(w/'native.log').write_text(q.stdout);(w/'native-diagnostics.log').write_text(q.stderr);q.check_returncode();print(q.stdout,end='')
