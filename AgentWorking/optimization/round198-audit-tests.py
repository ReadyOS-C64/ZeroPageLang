import json,sys
from pathlib import Path
sys.path.insert(0,'scripts');from optimization_report import digest
w=Path('build/opt-after/round198');sys.path.insert(0,str(w/'native'));from dead_audit import bind
head='* = $2000\n; zeropage_section_begin owner=function:f kind=code\nf:\n';tail='    rts\n; zeropage_section_end owner=function:f kind=code\n';catalog=dict(closed_program=True,image_unobserved=True,stack_unobserved=True)
def test(old,new,c=catalog):return bind([head+old+tail,head+new+tail],[{}]*2,[{}]*2,c)
cleanup='    lda #11\n    ldx #22\n    ldy #33\n    clc\n    clv\n';positive=[];negative=[]
ops=['lda #7','ldx #7','ldy #7','adc #7','sbc #7','and #7','ora #7','eor #7','cmp #7','cpx #7','cpy #7','tax','tay','txa','tya','inx','dex','iny','dey','asl','lsr','rol','ror','clc','sec','clv']
for op in ops:test('    '+op+'\n'+cleanup,cleanup);positive.append(op)
def reject(name,old,new,c=catalog):
 try:test(old,new,c)
 except (AssertionError,KeyError):negative.append(name);return
 raise AssertionError(('accepted unsafe deletion',name))
for op in ('lda #7','inx','dey','cmp #7','clv'):reject('live:'+op,'    '+op+'\n','')
reject('live-carry','    adc #7\n    lda #11\n    clv\n','    lda #11\n    clv\n')
reject('live-overflow','    adc #7\n    lda #11\n    clc\n','    lda #11\n    clc\n')
for op,branch in [('sec','bcs'),('and #128','bmi'),('lda #0','beq'),('clv','bvs')]:reject(branch,'    '+op+'\n    '+branch+' done\ndone:\n'+cleanup,'    '+branch+' done\ndone:\n'+cleanup)
reject('PHP','    cmp #7\n    php\n'+cleanup+'    plp\n','    php\n'+cleanup+'    plp\n')
for reg,op in [('a','lda #7'),('x','inx'),('y','dey')]:
 mark=f'; zeropage_private_local_store owner=f binding=v label=f_v byte=0 register={reg}\n';reject('source:'+reg,'    '+op+'\n'+mark+cleanup,mark+cleanup)
reject('unknown-source','    inx\n; zeropage_future_consumer\n'+cleanup,'; zeropage_future_consumer\n'+cleanup)
for op in ('lda $d020','lda f_v','inc f_v','pha','php','tsx','txs','nop','sed','cld','sei'):
 reject('effect:'+op,'    '+op+'\n'+cleanup,cleanup)
reject('own-backedge','loop:\n    ldx #7\n    jmp loop\n','loop:\n    jmp loop\n')
reject('simultaneous-NZ','    lda #1\n    ldx #2\n    lda #3\n    ldx #4\n    php\n    plp\n','    php\n    plp\n')
for field in ('closed_program','image_unobserved','stack_unobserved'):reject(field,'    inx\n'+cleanup,cleanup,dict(catalog,**{field:False}))
out=w/'audit-tests';out.mkdir(exist_ok=True);files=[Path(__file__),w/'native/dead_audit.py',w/'native/source_liveness.py'];(out/'proof.json').write_text(json.dumps(dict(status='green',negative_cases=len(negative),positive_cases=len(positive),negative=negative,positive=positive,method='Independent pure-op allowlist, full physical output masks and source-aware reverse def/use reject live registers/flags, branches, PHP, source readers, memory/stack/mode effects, own cycles and privacy failures.26 opcode positive controls require real subsequent kills.',sha256={str(p):digest(p)for p in files}),indent=2)+'\n');print(len(negative),'negatives',len(positive),'positive controls green')
