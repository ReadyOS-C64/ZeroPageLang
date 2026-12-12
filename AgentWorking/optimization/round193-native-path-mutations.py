"""Reject false path/caller/flags proofs on the actual branch source bodies."""
import copy,json,sys
from pathlib import Path
sys.path.insert(0,'scripts');from optimization_report import digest
from entry_audit import bind
from assignments import symbols
w=Path('build/opt-after/round193');n=w/'native';prototype='--prototype'in sys.argv;rows=[];files=[Path(__file__),n/'entry_audit.py',n/'path_values.py',n/'legacy_shift_audit.py']
for profile,index,compiler in(('primary',0,'zeropage-static'),('default',6,'zeropage-default-static')):
 old=Path('build/opt-after/round192/calls/artifacts/zeropage-static/branch/workload.prg')if profile=='primary'else Path('build/opt-after/round192/controls-after/zeropage-default-static/branch.prg')
 after=w/'prototype'/(str(index)+'.prg')if prototype else(w/'calls/artifacts/zeropage-static/branch/workload.prg'if profile=='primary'else w/'controls-after/zeropage-default-static/branch.prg')
 images=[old,after];texts=[Path(str(p)+'.asm').read_text()for p in images];labs=[symbols(p)for p in images];maps=[json.loads(Path(str(p)+'.zpmap.json').read_text())for p in images]
 cat_path=(Path('build/opt-after/round192/native')if prototype else n)/(profile+'-'+compiler+'-branch-parameters.json');cat=json.loads(cat_path.read_text());base=bind(texts,labs,maps,cat);assert base['removed_loads']==(4 if profile=='primary'else 1)
 kinds=['public','explicit-ABI','mixed-stack','image-observer','stack-observer','wrong-caller-A','interior-external-call','unscoped-external-call','backedge','non-load-edit','unknown-effect','live-NZ']
 if profile=='primary':kinds+=['one-arm-X-clobber','join-X-clobber','join-alias-write','memory-version','wrong-caller-X','missing-entry-masked-by-reload','nonowned-memory']
 for kind in kinds:
  ts=list(texts);c=copy.deepcopy(cat);ms=copy.deepcopy(maps)
  if kind in('public','explicit-ABI'):next(f for f in c['functions']if f['name']=='workload_charge')['root_reason']='source_export'if kind=='public'else'explicit_abi_policy'
  elif kind=='mixed-stack':next(f for f in c['functions']if f['name']=='workload_charge')['policy']='stack'
  elif kind=='image-observer':c['image_unobserved']=False
  elif kind=='stack-observer':c['stack_unobserved']=False
  elif kind=='wrong-caller-A':ts=[t.replace('    jsr workload_charge\n','    lda #9\n    jsr workload_charge\n')for t in ts]
  elif kind=='interior-external-call':ts=[t.replace('zeropage_test_exit:\n','    jsr if_0_else\nzeropage_test_exit:\n')for t in ts]
  elif kind=='unscoped-external-call':ts=[t+'\nzeropage_unscoped_hook:\n    jsr if_0_else\n    rts\n'for t in ts]
  elif kind=='backedge':ts=[t.replace('if_0_else:\n','if_0_else:\nzeropage_mut_loop:\n    cmp #13\n    bne zeropage_mut_loop\n')for t in ts]
  elif kind=='non-load-edit':ts[1]=ts[1].replace('    cmp #64\n','',1)
  elif kind=='unknown-effect':ts=[t.replace('if_0_else:\n','if_0_else:\n    lda (opaque),y\n')for t in ts]
  elif kind=='live-NZ':
   anchor='    lda workload_charge_total\n'if profile=='primary'else'    cmp #160\n';ts=[t.replace(anchor,'    php\n    plp\n'+anchor,1)for t in ts]
  elif kind=='one-arm-X-clobber':ts=[t.replace('if_0_then:\n','if_0_then:\n    inx\n')for t in ts]
  elif kind in('join-X-clobber','join-alias-write'):
   effect='inx'if kind=='join-X-clobber'else'inc workload_charge_total+1'
   diamond='    cmp #13\n    beq zeropage_mut_changed\n    jmp zeropage_mut_join\nzeropage_mut_changed:\n    '+effect+'\nzeropage_mut_join:\n'
   ts=[t.replace('if_0_then:\n','if_0_then:\n'+diamond)for t in ts]
  elif kind=='memory-version':ts=[t.replace('if_0_then:\n','if_0_then:\n    inc workload_charge_total+1\n    lda workload_charge_total+1\n')for t in ts]
  elif kind=='wrong-caller-X':ts=[t.replace('    stx workload_charge_total+1\n','    sty workload_charge_total+1\n')for t in ts]
  elif kind=='missing-entry-masked-by-reload':ts=[t.replace('workload_charge:\n','workload_charge:\n    ldx workload_charge_total+1\n').replace('    jsr workload_charge\n','    ldx #17\n    jsr workload_charge\n')for t in ts]
  elif kind=='nonowned-memory':next(s for s in ms[0]['sections']if s['kind']=='static_frame'and s['owner']=='function:workload_charge')['kind']='code'
  try:bind(ts,labs,ms,c)
  except(AssertionError,KeyError)as error:rows.append(dict(profile=profile,mutation=kind,detected=True,reason=str(error)))
  else:raise AssertionError(('accepted false path proof',profile,kind))
 files.extend([cat_path,*[Path(str(p)+s)for p in images for s in('','.asm','.labels','.zpmap.json')]])
out=(w/'prototype-negative'if prototype else n/'path-mutations');out.mkdir(exist_ok=True)
(out/'proof.json').write_text(json.dumps(dict(status='green',mutation_cases=len(rows),prototype=prototype,rows=rows,method='Actual primary/default branch edit certificates: alter both streams together for false path or caller facts, preserving the exact load-only edit shape. Independent forward predecessor meets must detect one-edge clobbers, joins, aliased/RMW memory versions, external interior entries and loops. Caller proofs, actual source roots, ownership and all-path live NZ remain mandatory. These falsifications do not change any production image or weaken runtime comparison.',sha256={str(p):digest(p)for p in files}),indent=2)+'\n')
print(len(rows),'false private CFG certificates rejected')
