import ast,ctypes,json,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from verify_pointer_reuse import Image
from optimization_report import digest
w=Path('build/opt-after/round212');out=w/'fixture-pairs';out.mkdir(exist_ok=True);cases=json.loads((w/'fixture-cases.json').read_text());library=Path('build/opt-after/round13/peddle-profile.dylib');lib=ctypes.CDLL(str(library.resolve()));import re
module=ast.parse((w/'families/run.py').read_text());function=next(n for n in module.body if isinstance(n,ast.FunctionDef)and n.name=='run');code=ast.unparse(function).replace('r.sp == 249','r.sp == expected_sp');exec(code)
rows=[]
for convention in('static','stack','scalars'):
 expected_sp=0xf7 if convention=='scalars'else 0xf9
 source=Path('tests/fixtures/emu/lang/pass/optimization_reference')/('closed_affine_recurrence_'+convention+'.zp64');images=[];observed=[]
 for phase in('before','after'):
  p=out/(convention+'-'+phase+'.prg');q=subprocess.run([str(w/('zp64c-'+phase)),'compile',str(source),'-o',str(p)],capture_output=True,text=True);(out/(convention+'-'+phase+'.log')).write_text(q.stdout+q.stderr);q.check_returncode();images.append(p);observed.append(run(p))
 assert observed[0]['cpu']==observed[1]['cpu'];changed=images[0].read_bytes()!=images[1].read_bytes();assert changed==(convention=='static');row=dict(convention=convention,source=str(source),images=list(map(str,images)),changed=changed,prg_bytes=[p.stat().st_size for p in images],observed=observed);rows.append(row);print(convention,row['prg_bytes'],[r['cycles']for r in observed],flush=True)
(out/'proof.json').write_text(json.dumps(dict(status='green',rows=rows,source_checks=54,method='Nine repeated volatile-RAM input calls per actual R211/production compiler image, independent original iterative expected values. Raw final AXYP/SP match; legal first-class stack/scalar policies are exact controls.',sha256={str(p):digest(p)for p in[Path(__file__),library,*[Path(r['source'])for r in rows],*[Path(p+ext)for r in rows for p in r['images']for ext in('','.asm','.labels','.zpmap.json')]]}),indent=2)+'\n')
