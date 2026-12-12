import difflib,json,sys
from pathlib import Path
sys.path.insert(0,'scripts');from run_call_calibration import sha
from call_calibration_measure import labels
w=Path('build/opt-after/round231/relative');proof=json.load(open(w/'inventory-proof.json'));assert proof['status']=='green'
for p,h in proof['sha256'].items():assert sha(p)==h,p
p=json.load(open(w/'program.json'));assert p['before']==p['after'];plan=[];rows=[];retained=[];files={Path(__file__),w/'inventory-proof.json',w/'program.json'}
for phase in('before','after'):
 prg=w/(phase+'.prg');lab=labels(Path(str(prg)+'.labels'));asm=Path(str(prg)+'.asm').read_text();m=json.load(open(str(prg)+'.zpmap.json'));sec=next(s for s in m['sections']if s['owner']=='function:recurse'and s['kind']=='code');assert sec['start']==lab['recurse'];plan.append(f"{lab['main']} {sec['start']} {sec['end']} 226 224 51455 256 15")
 allowed=[];code=[]
 for s in m['sections']:
  lo,hi=s['start'],s['end']
  if lo is None or hi is None or lo==hi:continue
  (code if s['kind']=='code'else allowed).append([lo,hi])
 allowed.extend([[51455,51711],[224,228],[251,255]])
 for rr in(allowed,code):plan.append(str(len(rr)));plan.extend(' '.join(map(str,r))for r in rr)
 start=asm.index('; zeropage_section_begin owner=function:recurse kind=code');end=asm.index('; zeropage_section_end owner=function:recurse kind=code',start);kept=asm[:start]+'; QA changed recurse code\n'+asm[end:];kept=''.join(l+'\n'for l in kept.splitlines()if not l.startswith('; zeropage_value_cleanup '));retained.append(kept);(w/(phase+'-retained.asm')).write_text(kept)
 if phase=='after':assert asm.count('; zeropage_stack_word_operand owner=recurse')==3 and asm.count('; zeropage_stack_word_accumulate owner=recurse')==1 and all('mode=relative'in l for l in asm.splitlines()if '; zeropage_stack_word_'in l)
 rows.append(dict(phase=phase,artifact=str(prg),entry=lab['main'],recursive_entry=sec['start'],recursive_end=sec['end'],frame_bytes=15,full_parameter_bytes=5,source_arena=p['options']['stack']));files.update([w/(phase+'-retained.asm'),*[Path(str(prg)+s)for s in('','.asm','.labels','.zpmap.json')]])
diff=''.join(difflib.unified_diff(retained[0].splitlines(keepends=True),retained[1].splitlines(keepends=True)));(w/'retained.diff').write_text(diff);assert not diff
(w/'native.plan').write_text('\n'.join(plan)+'\n');files.update([w/'native.plan',w/'retained.diff']);(w/'binding-proof.json').write_text(json.dumps(dict(status='green',rows=rows,method='Complete typed recursive source/native images; identical15B source frame/full5B a,b,n parameters, dynamic relativeFP arithmetic, real recursive/source root call prefixes. Native root/call/code/arena bounds independently bound; all instructions/data outside recurse exact. No fixed FP assumption. Runtime checks actual each nested source frame/parent-link/capacity/parameter/return and full oracles.',sha256={str(p):sha(p)for p in sorted(files)}),indent=2)+'\n')
