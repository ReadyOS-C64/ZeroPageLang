"""Falsify real stack read address/value/dead-NZ certificates."""
import copy,json,sys
from pathlib import Path
sys.path.insert(0,'scripts');from optimization_report import digest
from entry_audit import bind
from assignments import symbols
w=Path('build/opt-after/round191');n=w/'native';prototype='--prototype'in sys.argv;rows=[];files=[Path(__file__),*[n/p for p in('arena_addresses.py','arena_values.py','entry_audit.py','path_values.py','legacy_shift_audit.py')]]
for profile,index,compiler in(('primary',3,'zeropage-stack'),('default',9,'zeropage-default-stack')):
 old=Path('build/opt-after/round190/calls/artifacts/zeropage-stack/branch/workload.prg')if profile=='primary'else Path('build/opt-after/round190/controls-after/zeropage-default-stack/branch.prg');new=w/'prototype'/(str(index)+'.prg')if prototype else(w/'calls/artifacts/zeropage-stack/branch/workload.prg'if profile=='primary'else w/'controls-after/zeropage-default-stack/branch.prg');images=[old,new];texts=[Path(str(p)+'.asm').read_text()for p in images];labels=[symbols(p)for p in images];maps=[json.loads(Path(str(p)+'.zpmap.json').read_text())for p in images];catalog_path=w/'prototype'/(profile+'-parameters.json')if prototype else n/(profile+'-'+compiler+'-branch-parameters.json');catalog=json.loads(catalog_path.read_text());base=bind(texts,labels,maps,catalog);assert base['removed_loads']==1 and base['path_proofs'][0]['address']==0xc802
 kinds=('public','foreign-root','nonprivate-arena','stack-observer','image-observer','range-outside','wrong-zp-binding','wrong-Y','wrong-FP','missing-producer','A-clobber','aliased-RMW','aliased-store','one-edge-A','one-edge-alias','memory-version','interior-call','unscoped-call','backedge','unknown-A-read','live-N','live-status','removed-Y','non-load-edit')
 for kind in kinds:
  ts=list(texts);c=copy.deepcopy(catalog)
  if kind=='public':c['closed_program']=False
  elif kind=='foreign-root':next(f for f in c['functions']if f['name']=='workload_charge')['root_reason']='module_export'
  elif kind=='nonprivate-arena':c['stack_private']=False
  elif kind=='stack-observer':c['stack_unobserved']=False
  elif kind=='image-observer':c['image_unobserved']=False
  elif kind=='range-outside':c['stack']['capacity']=1
  elif kind=='wrong-zp-binding':c['stack']['zp_fp']+=1
  elif kind=='wrong-Y':ts=[t.replace('    ldy #$02\n','    ldy #$03\n')for t in ts]
  elif kind=='wrong-FP':ts=[t.replace('    sta zeropage_stack_fp\n','    ldx #1\n    stx zeropage_stack_fp\n')for t in ts]
  elif kind=='missing-producer':ts=[t.replace('    lda $c802\n','    lda $c803\n')for t in ts]
  elif kind in('A-clobber','aliased-RMW','aliased-store','memory-version','unknown-A-read'):
   effect={'A-clobber':'lda #17','aliased-RMW':'inc $c802','aliased-store':'ldx #17\n    stx $c802','memory-version':'inc $c802\n    ldx $c802','unknown-A-read':'lda $d012'}[kind];ts=[t.replace('if_0_else:\n','if_0_else:\n    '+effect+'\n')for t in ts]
  elif kind in('one-edge-A','one-edge-alias'):
   effect='lda #17'if kind=='one-edge-A'else'inc $c802';diamond='    cmp #13\n    beq zeropage_mut_changed\n    jmp zeropage_mut_join\nzeropage_mut_changed:\n    '+effect+'\nzeropage_mut_join:\n';ts=[t.replace('if_0_else:\n','if_0_else:\n'+diamond)for t in ts]
  elif kind=='interior-call':ts=[t.replace('zeropage_test_exit:\n','    jsr if_0_else\nzeropage_test_exit:\n')for t in ts]
  elif kind=='unscoped-call':ts=[t+'\nzeropage_external_hook:\n    jsr if_0_else\n    rts\n'for t in ts]
  elif kind=='backedge':ts=[t.replace('if_0_else:\n','if_0_else:\nzeropage_mut_loop:\n    cmp #13\n    bne zeropage_mut_loop\n')for t in ts]
  elif kind in('live-N','live-status'):
   effect='bmi if_2_else'if kind=='live-N'else'php\n    plp';ts=[t.replace('    cmp #$a0\n','    '+effect+'\n    cmp #$a0\n')for t in ts]
  elif kind=='removed-Y':ts[1]=ts[1].replace('    ldy #$02\n','',1)
  elif kind=='non-load-edit':ts[1]=ts[1].replace('    adc #$03\n','    adc #$04\n',1)
  try:bind(ts,labels,maps,c)
  except(AssertionError,KeyError)as error:rows.append(dict(profile=profile,mutation=kind,detected=True,reason=str(error)))
  else:raise AssertionError(('accepted false stack read certificate',profile,kind))
 files.extend([catalog_path,*[Path(str(p)+s)for p in images for s in('','.asm','.labels','.zpmap.json')]])
out=w/'prototype-negative'if prototype else n/'stack-mutations';out.mkdir(exist_ok=True)
(out/'proof.json').write_text(json.dumps(dict(status='green',prototype=prototype,mutation_cases=len(rows),rows=rows,method='Actual primary/default stack branch read deletion. Alter both streams together to falsify address, byte or flag facts while preserving the exact edit shape; separately reject removed Y setup and unrelated edits. Independent forward literal/callee analysis starts at unknown main, resolves actual equates, and never reads production pointer certificates. Local forward root/value meets check all predecessors, aliases and memory versions. Source-private arenas, roots and physical observers remain mandatory.',sha256={str(p):digest(p)for p in files}),indent=2)+'\n');print(len(rows),'false stack read certificates rejected')
