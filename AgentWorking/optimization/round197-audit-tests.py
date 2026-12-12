import json,sys
from pathlib import Path
sys.path.insert(0,'scripts');from optimization_report import digest
w=Path('build/opt-after/round197');sys.path.insert(0,str(w/'native'));from reload_audit import bind
head='* = $2000\n; zeropage_section_begin owner=function:f kind=code\nf:\n'
tail='    rts\n; zeropage_section_end owner=function:f kind=code\n'
labels={'f':0x2000,'f_a':0x2100,'f_b':0x2101,'f_word':0x2102,'f_hi':0x2103};maps={'sections':[dict(kind='static_frame',start=0x2100,end=0x2104,owner='function:f')], 'prg':dict(load=0x2000,bytes=0x106)};catalog=dict(closed_program=True,image_unobserved=True,stack_unobserved=True)
def test(old,new,c=catalog):return bind([head+old+tail,head+new+tail],[labels]*2,[maps]*2,c)
positive=[]
for reg in ('a','x','y'):
 kill='ldx #9'if reg=='a'else'lda #9';test(f'    ld{reg} f_a\n    ld{reg} f_a\n    {kill}\n',f'    ld{reg} f_a\n    {kill}\n');positive.append(reg)
test('    lda f_a\n    sta f_b\n    lda f_b\n    ldx #9\n','    lda f_a\n    sta f_b\n    ldx #9\n');positive.append('store')
test('    ldx f_a\n    txa\n    lda f_a\n    ldx #9\n','    ldx f_a\n    txa\n    ldx #9\n');positive.append('transfer')
negative=[]
def reject(name,old,new,c=catalog):
 try:test(old,new,c)
 except (AssertionError,KeyError):negative.append(name);return
 raise AssertionError(('accepted unsafe deletion',name))
for name,prefix,arg,op in [
 ('wrong-register','    lda f_a\n','f_a','ldx'),('wrong-byte','    lda f_b\n','f_a','lda'),
 ('mutation','    lda f_a\n    inc f_a\n','f_a','lda'),
 ('overlap','    lda f_word+1\n    inc f_hi\n','f_word+1','lda'),
 ('device','    lda $d020\n','$d020','lda'),('indexed','    lda f_a,x\n','f_a,x','lda'),
 ('call','    lda f_a\n    jsr f\n','f_a','lda'),('join','    lda f_a\njoin:\n','f_a','lda'),
 ('source-barrier','    lda f_a\n; zeropage_future_consumer\n','f_a','lda')]:
 reject(name,prefix+f'    {op} {arg}\n    ldy #9\n',prefix+'    ldy #9\n')
reject('live-NZ','    lda f_a\n    cmp #7\n    lda f_a\n    bne done\ndone:\n','    lda f_a\n    cmp #7\n    bne done\ndone:\n')
reject('simultaneous-NZ','    ldx f_a\n    lda f_b\n    ldx f_a\n    lda f_b\n','    ldx f_a\n    lda f_b\n')
reject('source-publication','    lda f_a\n; zeropage_private_local_store owner=f binding=a label=f_a byte=0 register=a\n    lda f_a\n    ldx #9\n','    lda f_a\n    ldx #9\n')
reject('hardware','    lda f_a\n    pha\n    lda f_a\n    ldx #9\n','    lda f_a\n    ldx #9\n')
old='    lda f_a\n    lda f_a\n    ldx #9\n';new='    lda f_a\n    ldx #9\n'
for field in ('closed_program','image_unobserved','stack_unobserved'):reject(field,old,new,dict(catalog,**{field:False}))
out=w/'audit-tests';out.mkdir(exist_ok=True);files=[Path(__file__),w/'native/reload_audit.py',w/'native/source_liveness.py'];(out/'proof.json').write_text(json.dumps(dict(status='green',negative_cases=len(negative),positive_cases=len(positive),negative=negative,positive=positive,method='Independent actual-address byte value numbers and simultaneous source-aware NZ reject stale/overlapping/volatile/indexed facts, wrong registers, calls/entries/source observers, missing stack/source events and privacy failures.',sha256={str(p):digest(p)for p in files}),indent=2)+'\n');print(len(negative),'negatives',len(positive),'positive controls green')
