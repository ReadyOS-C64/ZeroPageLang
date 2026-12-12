"""Falsify all-caller, source-root, ownership, exact-edit and flag certificates."""
import copy,json,sys
from pathlib import Path
sys.path.insert(0,'scripts');from optimization_report import digest
from entry_audit import audit,bind
from assignments import symbols
w=Path('build/opt-after/round198');n=w/'native';rows=[];files=[Path(__file__),n/'entry_audit.py',n/'legacy_shift_audit.py']
for workload in('branch','nested'):
 images=[Path('build/opt-after/round195/calls/artifacts/zeropage-static')/workload/'workload.prg',w/'calls/artifacts/zeropage-static'/workload/'workload.prg']
 texts=[Path(str(i)+'.asm').read_text()for i in images];labs=[symbols(i)for i in images];maps=[json.loads(Path(str(i)+'.zpmap.json').read_text())for i in images]
 cat_path=n/('primary-zeropage-static-'+workload+'-parameters.json');cat=json.loads(cat_path.read_text());base=bind(texts,labs,maps,cat);assert base['removed_loads']==base['edges']==1
 owner='workload_charge'if workload=='branch'else'workload_update';kinds=['public','explicit-ABI','mixed-stack','image-observer','stack-observer','extra-unproved-edge','live-NZ','address-escape','inline-ASM','second-deletion']
 kinds+=['wrong-store-register','clobber-incoming-A','aliased-write','nonowned-frame']if workload=='branch'else['wrong-incoming-X']
 for kind in kinds:
  ts=list(texts);c=copy.deepcopy(cat);ms=copy.deepcopy(maps)
  if kind in('public','explicit-ABI'):next(f for f in c['functions']if f['name']==owner)['root_reason']='source_export'if kind=='public'else'explicit_abi_policy'
  elif kind=='mixed-stack':next(f for f in c['functions']if f['name']==owner)['policy']='stack'
  elif kind=='image-observer':c['image_unobserved']=False
  elif kind=='stack-observer':c['stack_unobserved']=False
  elif kind=='extra-unproved-edge':ts=[t+'\n; zeropage_section_begin owner=function:main kind=code\n    jsr '+owner+'\n; zeropage_section_end owner=function:main kind=code\n'for t in ts]
  elif kind=='live-NZ':
   old='    cmp #64\n'if workload=='branch'else'    lda workload_update_input\n'
   ts=[t.replace(old,'    php\n',1)for t in ts]
  elif kind=='address-escape':ts=[t+'address_table:\n    .word '+owner+'\n'for t in ts]
  elif kind=='inline-ASM':ts=[t+'; inline asm\n; end inline asm\n'for t in ts]
  elif kind=='second-deletion':
   old='    cmp #64\n'if workload=='branch'else'    lda workload_update_input\n';assert old in ts[1];ts[1]=ts[1].replace(old,'',1)
  elif kind=='wrong-store-register':ts=[t.replace('    sta workload_charge_sample\n','    stx workload_charge_sample\n')for t in ts]
  elif kind=='clobber-incoming-A':ts=[t.replace('    jsr workload_charge\n','    lda #9\n    jsr workload_charge\n')for t in ts]
  elif kind=='aliased-write':ts=[t.replace('    jsr workload_charge\n','    inc workload_charge_sample\n    jsr workload_charge\n')for t in ts]
  elif kind=='nonowned-frame':next(s for s in ms[0]['sections']if s['kind']=='static_frame'and s['owner']=='function:workload_charge')['kind']='rodata'
  elif kind=='wrong-incoming-X':
   old='    ldx #0\n    lda workload_run_i';assert all(old in t for t in ts);ts=[t.replace(old,'    ldx #1\n    lda workload_run_i')for t in ts]
  try:bind(ts,labs,ms,c)
  except(AssertionError,KeyError)as error:rows.append(dict(workload=workload,mutation=kind,detected=True,reason=str(error)))
  else:raise AssertionError(('accepted entry mutation',workload,kind))
 files.extend([cat_path,*[Path(str(i)+s)for i in images for s in('','.asm','.labels','.zpmap.json')]])
out=n/'entry-mutations';out.mkdir(exist_ok=True)
(out/'proof.json').write_text(json.dumps(dict(status='green',mutation_cases=len(rows),rows=rows,method='Twenty-five corruptions of the actual branch/nested before/after edit certificates. Both assembly streams are changed together when falsifying a caller fact, so exact edit comparison alone cannot detect the error. Independent forward byte availability, frontend roots, owned RAM and all-path NZ must reject. No production images or native protocols are weakened.',sha256={str(p):digest(p)for p in files}),indent=2)+'\n')
print(len(rows),'entry certificate mutations rejected')
