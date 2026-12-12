"""Falsify independent old/source pointer-byte equality on real branch code."""
import copy,json,sys
from pathlib import Path
sys.path.insert(0,'scripts');from optimization_report import digest
from entry_audit import bind
from assignments import symbols
w=Path('build/opt-after/round184');n=w/'native';prototype='--prototype'in sys.argv;rows=[];files=[Path(__file__),n/'arena_addresses.py',n/'entry_audit.py',n/'legacy_shift_audit.py']
for profile,index,compiler in(('primary',3,'zeropage-stack'),('default',9,'zeropage-default-stack')):
 old=Path('build/opt-after/round183/calls/artifacts/zeropage-stack/branch/workload.prg')if profile=='primary'else Path('build/opt-after/round183/controls-after/zeropage-default-stack/branch.prg');new=w/'prototype'/(str(index)+'.prg')if prototype else(w/'calls/artifacts/zeropage-stack/branch/workload.prg'if profile=='primary'else w/'controls-after/zeropage-default-stack/branch.prg');images=[old,new];texts=[Path(str(p)+'.asm').read_text()for p in images];labels=[symbols(p)for p in images];maps=[json.loads(Path(str(p)+'.zpmap.json').read_text())for p in images];catalog_path=w/'prototype'/(profile+'-'+compiler+'-branch-parameters.json')if prototype else n/(profile+'-'+compiler+'-branch-parameters.json');catalog=json.loads(catalog_path.read_text());good=bind(texts,labels,maps,catalog);assert good['pointer_stores']==1
 for text in texts:assert text.count('    ldy #$c8\n')==1
 for kind in('public','foreign-root','nonprivate','image-observer','physical-observer','wrong-binding','wrong-stored-byte','Y-clobber','changed-previous-byte','unknown-previous-byte','one-edge-previous','one-edge-source','removed-producer','non-store-edit','non-pointer-store','different-store-register','missing-initialization'):
  ts=list(texts);c=copy.deepcopy(catalog);anchor='    ldy #$c8\n'
  if kind=='public':c['closed_program']=False
  elif kind=='foreign-root':next(f for f in c['functions']if f['name']=='workload_charge')['root_reason']='module_export'
  elif kind=='nonprivate':c['stack_private']=False
  elif kind=='image-observer':c['image_unobserved']=False
  elif kind=='physical-observer':c['stack_unobserved']=False
  elif kind=='wrong-binding':c['stack']['zp_sp']+=1
  elif kind=='wrong-stored-byte':ts=[t.replace(anchor,'    ldy #$c9\n')for t in ts]
  elif kind=='Y-clobber':ts=[t.replace(anchor,anchor+'    iny\n')for t in ts]
  elif kind in('changed-previous-byte','unknown-previous-byte'):
   effect='ldy #$c9'if kind=='changed-previous-byte'else'ldy $c100';ts=[t.replace(anchor,'    '+effect+'\n    sty zeropage_stack_sp+1\n'+anchor)for t in ts]
  elif kind=='one-edge-previous':
   diamond='    ldy $c100\n    cpy #1\n    beq zeropage_mut_change\n    jmp zeropage_mut_join\nzeropage_mut_change:\n    ldy #$c9\n    sty zeropage_stack_sp+1\nzeropage_mut_join:\n';ts=[t.replace(anchor,diamond+anchor)for t in ts]
  elif kind=='one-edge-source':
   diamond='    ldy $c100\n    cpy #1\n    beq zeropage_mut_change\n    ldy #$c8\n    jmp zeropage_mut_join\nzeropage_mut_change:\n    ldy #$c9\nzeropage_mut_join:\n';ts=[t.replace(anchor,diamond)for t in ts]
  elif kind=='removed-producer':ts[1]=ts[1].replace(anchor,'')
  elif kind=='non-store-edit':ts[1]=ts[1].replace('    adc #9\n','    adc #10\n',1)if'    adc #9\n'in ts[1]else ts[1].replace('    lda #9\n','    lda #10\n',1)
  elif kind=='non-pointer-store':ts[0]=ts[0].replace('    sty zeropage_stack_sp+1\n','    sty workload_run_i\n',1)
  elif kind=='different-store-register':ts[0]=ts[0].replace('    sty zeropage_stack_sp+1\n','    sta zeropage_stack_sp+1\n',1)
  elif kind=='missing-initialization':ts=[t.replace('    sta zeropage_stack_sp+1\n','',1)for t in ts]
  try:bind(ts,labels,maps,c)
  except(AssertionError,KeyError)as error:rows.append(dict(profile=profile,mutation=kind,detected=True,reason=str(error)))
  else:raise AssertionError(('false store certificate accepted',profile,kind))
 files.extend([catalog_path,*[Path(str(p)+s)for p in images for s in('','.asm','.labels','.zpmap.json')]])
out=w/'prototype-negative'if prototype else n/'store-mutations';out.mkdir(exist_ok=True)
(out/'proof.json').write_text(json.dumps(dict(status='green',prototype=prototype,mutation_cases=len(rows),rows=rows,method='Alter both actual branch streams together to falsify previous/stored byte equality while preserving the exact single-store edit. Test one-edge source/memory changes, unknown RAM, missing initialization, literal/register clobbers and source-private/observer bindings. Separately reject removed producers, unrelated stores/edits and a different source register. Independent main/callee byte interpretation supplies every premise; no production store certificate is used.',sha256={str(p):digest(p)for p in files}),indent=2)+'\n');print(len(rows),'false pointer-store certificates rejected')
