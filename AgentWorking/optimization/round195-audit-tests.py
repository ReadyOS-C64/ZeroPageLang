"""Independent loan/caller/source-consumer mutation controls."""
import json,sys
from pathlib import Path
sys.path.insert(0,'scripts');from optimization_report import digest
sys.path.insert(0,'build/opt-after/round195/native');from loan_audit import shape,bind,graph,dead_y,returns
from assignments import symbols
w=Path('build/opt-after/round195');out=w/'audit-tests';out.mkdir(exist_ok=True);rows=[];positive=[]
images=[w/'masked-before/static/workload.prg',w/'masked-after/static/workload.prg'];texts=[Path(str(p)+'.asm').read_text()for p in images];lab=[symbols(p)for p in images];maps=[json.loads(Path(str(p)+'.zpmap.json').read_text())for p in images];catalog=json.loads((w/'native/zeropage-masked-static-bridge-types.json').read_text())
r=bind(texts,lab,maps,catalog);assert len(r['register_loans'])==2 and 'workload_run'in r['dead_y_returns'];positive.append('actual-masked-static-all-caller-loans')
def reject(name,mutated,c=catalog):
 try:bind(mutated,lab,maps,c)
 except (AssertionError,KeyError)as e:rows.append(dict(name=name,rejected=True,reason=str(e)))
 else:raise AssertionError(('invalid loan accepted',name))
for name,old,new in [('read-Y-after-call','    jsr workload_root\n','    jsr workload_root\n    sty zeropage_ptr_value\n'),('source-Y-after-call','    jsr workload_root\n','    jsr workload_root\n    ; zeropage_private_local_store owner=benchmark binding=seed label=benchmark_seed byte=0 register=y\n'),('unknown-source-after-call','    jsr workload_root\n','    jsr workload_root\n    ; zeropage_future_consumer register=y\n'),('second-live-caller','main:\n','main:\n    jsr workload_run\n    sty zeropage_ptr_value\n'),('tail-entry','    jsr workload_run\n','    jmp workload_run\n')]:
 reject(name,[t.replace(old,new)for t in texts])
for premise in ('closed_program','stack_unobserved','image_unobserved'):
 bad=dict(catalog);bad[premise]=False;reject('premise:'+premise,texts,bad)
for value in ('tya','tsx','php','entry:','; zeropage_private_parameter_store caller=workload_run owner=workload_step binding=input label=workload_step_input byte=1 register=y'):
 changed=[t.replace('    txa\n    adc #129\n','    '+value+'\n    adc #129\n',1)for t in texts];reject('packet:'+value,changed)
for replacement in ('tax','pla','lda #0'):
 reject('wrong-save:'+replacement,[texts[0],texts[1].replace('    tay\n    txa\n    adc #129\n','    '+replacement+'\n    txa\n    adc #129\n',1)])
# Check cycles by independent reachability, including a later consumer outside
# the cycle; no bound/termination assumption is used.
head='; zeropage_section_begin owner=function:f kind=code\nf:\n';tail='    rts\n; zeropage_section_end owner=function:f kind=code\n'
for name,body,want in [('unread-cycle','loop:\n    bcc loop\n    ldy #1\n',True),('exit-read','loop:\n    bcc loop\n    sty cell\n    ldy #1\n',False),('joined-read','    bcc read\n    ldy #1\n    jmp done\nread:\n    sty cell\ndone:\n',False),('unknown','    jsr other\n    ldy #1\n',False)]:
 g=graph(head+body+tail);assert dead_y(g,2,'function:f',False)==want;positive.append('graph:'+name)
files=[Path(__file__),w/'native/loan_audit.py',w/'native/source_liveness.py',w/'native/zeropage-masked-static-bridge-types.json',*[Path(str(p)+s)for p in images for s in ('','.asm','.labels','.zpmap.json')]]
(out/'proof.json').write_text(json.dumps(dict(status='green',negative_cases=len(rows),positive_cases=len(positive),rows=rows,positive=positive,method='Actual private word loans require all-caller Y liveness, not a generic ABI mask. Machine/virtual/unknown Y consumers, second callers, tail entry, privacy/observer failures, changed save and internal source/entry/SP events reject. Independent graph checks distinguish unread cycles from reads on exits/joins and opaque calls.',sha256={str(p):digest(p)for p in files}),indent=2)+'\n');print(len(rows),'negative loan certificates;',len(positive),'positive graph/source controls')
