"""Falsify exact transfer shapes, all-caller facts and complete private paths."""
import copy,json,sys
from pathlib import Path
sys.path.insert(0,'scripts');from optimization_report import digest
from entry_audit import bind
from assignments import symbols
w=Path('build/opt-after/round182');n=w/'native';prototype='--prototype'in sys.argv
before=Path('build/opt-after/round181/controls-after/zeropage-default-static/branch.prg');after=w/'prototype/6.prg'if prototype else w/'controls-after/zeropage-default-static/branch.prg';images=[before,after];texts=[Path(str(p)+'.asm').read_text()for p in images];labs=[symbols(p)for p in images];maps=[json.loads(Path(str(p)+'.zpmap.json').read_text())for p in images]
cat_path=(Path('build/opt-after/round181/native')if prototype else n)/'default-zeropage-default-static-branch-parameters.json';cat=json.loads(cat_path.read_text());good=bind(texts,labs,maps,cat);assert good['replaced_loads']==3 and good['removed_loads']==0
rows=[]
kinds=('public','explicit-ABI','mixed-stack','image-observer','stack-observer','wrong-caller-X','wrong-source-Y','wrong-destination','deleted-transfer','inserted-instruction','non-load-edit','interior-call','unscoped-call','backedge','one-arm-X-clobber','one-arm-alias','join-X-clobber','join-alias','memory-version','external-call','unknown-effect','missing-entry-masked-by-reload','nonowned-memory')
for kind in kinds:
 ts=list(texts);ms=copy.deepcopy(maps);c=copy.deepcopy(cat)
 if kind in('public','explicit-ABI'):next(f for f in c['functions']if f['name']=='workload_charge')['root_reason']='source_export'if kind=='public'else'explicit_abi_policy'
 elif kind=='mixed-stack':next(f for f in c['functions']if f['name']=='workload_charge')['policy']='stack'
 elif kind=='image-observer':c['image_unobserved']=False
 elif kind=='stack-observer':c['stack_unobserved']=False
 elif kind=='wrong-caller-X':ts=[t.replace('    stx workload_charge_total+1\n','    sty workload_charge_total+1\n')for t in ts]
 elif kind=='wrong-source-Y':ts[1]=ts[1].replace('    txa\n','    tya\n',1)
 elif kind=='wrong-destination':ts[1]=ts[1].replace('    txa\n','    tax\n',1)
 elif kind=='deleted-transfer':ts[1]=ts[1].replace('    txa\n','',1)
 elif kind=='inserted-instruction':ts[1]=ts[1].replace('    txa\n','    txa\n    nop\n',1)
 elif kind=='non-load-edit':ts[1]=ts[1].replace('    adc #3\n','    adc #4\n',1)
 elif kind=='interior-call':ts=[t.replace('zeropage_test_exit:\n','    jsr if_0_then\nzeropage_test_exit:\n')for t in ts]
 elif kind=='unscoped-call':ts=[t+'\nzeropage_external_hook:\n    jsr if_0_then\n    rts\n'for t in ts]
 elif kind=='backedge':ts=[t.replace('if_0_then:\n','if_0_then:\nzeropage_mut_loop:\n    cmp #13\n    bne zeropage_mut_loop\n')for t in ts]
 elif kind in('one-arm-X-clobber','one-arm-alias','memory-version','external-call','unknown-effect'):
  effect={'one-arm-X-clobber':'inx','one-arm-alias':'inc workload_charge_total+1','memory-version':'inc workload_charge_total+1\n    lda workload_charge_total+1','external-call':'jsr $ffd2','unknown-effect':'lda (opaque),y'}[kind];ts=[t.replace('if_0_then:\n','if_0_then:\n    '+effect+'\n')for t in ts]
 elif kind in('join-X-clobber','join-alias'):
  effect='inx'if kind=='join-X-clobber'else'inc workload_charge_total+1';diamond='    cmp #13\n    beq zeropage_mut_changed\n    jmp zeropage_mut_join\nzeropage_mut_changed:\n    '+effect+'\nzeropage_mut_join:\n';ts=[t.replace('if_0_then:\n','if_0_then:\n'+diamond)for t in ts]
 elif kind=='missing-entry-masked-by-reload':ts=[t.replace('workload_charge:\n','workload_charge:\n    ldx workload_charge_total+1\n').replace('    jsr workload_charge\n','    ldx #17\n    jsr workload_charge\n')for t in ts]
 elif kind=='nonowned-memory':next(s for s in ms[0]['sections']if s['kind']=='static_frame'and s['owner']=='function:workload_charge')['kind']='code'
 try:bind(ts,labs,ms,c)
 except(AssertionError,KeyError)as error:rows.append(dict(mutation=kind,detected=True,reason=str(error)))
 else:raise AssertionError(('false transfer certificate accepted',kind))
out=w/'prototype-negative'if prototype else n/'transfer-mutations';out.mkdir(exist_ok=True);files=[Path(__file__),n/'entry_audit.py',n/'path_values.py',n/'legacy_shift_audit.py',cat_path,*[Path(str(p)+s)for p in images for s in('','.asm','.labels','.zpmap.json')]]
(out/'proof.json').write_text(json.dumps(dict(status='green',mutation_cases=len(rows),prototype=prototype,baseline=good,rows=rows,method='Actual three default-entry branch transfer sites. Falsify both assembly streams together for false caller/path facts while retaining exact replacement shape; independently falsify source/destination opcodes and edits. Forward predecessor meets, full caller byte values, actual frontend roots and visible owned memory must reject every case. No production image or runtime comparator is modified.',sha256={str(p):digest(p)for p in files}),indent=2)+'\n');print(len(rows),'false transfer certificates rejected')
