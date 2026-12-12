"""Adversarial constant-source/read/flag/privacy certificates."""
import json,sys
from pathlib import Path
sys.path.insert(0,'scripts');from optimization_report import digest
sys.path.insert(0,'build/opt-after/round196/native');from known_audit import bind,shape
w=Path('build/opt-after/round196');out=w/'audit-tests';out.mkdir(exist_ok=True);rows=[];positive=[]
head='; zeropage_section_begin owner=function:f kind=code\nf:\n';tail='    rts\n; zeropage_section_end owner=function:f kind=code\n';catalog=dict(closed_program=True,stack_unobserved=True,image_unobserved=True)
def check(name,before,after,want):
 try:bind([head+before+tail,head+after+tail],[{},{}],[{},{}],catalog)
 except (AssertionError,KeyError)as e:
  assert not want,(name,e);rows.append(dict(name=name,rejected=True,reason=str(e)))
 else:assert want,('invalid known byte accepted',name);positive.append(name)
for op,value in [('ora',0),('eor',0),('and',255)]:
 check('positive:'+op,f'    lda #{value}\n    {op} cell\n','    lda cell\n',True)
 check('wrong-known:'+op,f'    lda #{value^1}\n    {op} cell\n','    lda cell\n',False)
for name,body in [('entry','entry:\n'),('unknown-source','    ; zeropage_future_consumer register=a\n'),('changing-A','    adc #0\n'),('call','    jsr other\n')]:
 check(name,'    lda #0\n'+body+'    ora cell\n',body+'    lda cell\n',False)
event='    ; zeropage_private_local_store owner=f binding=v label=f_v byte=1 register=a\n'
check('full-source-byte','    lda #0\n'+event+'    ora cell\n',event+'    lda cell\n',False)
check('memory-read-deletion','    lda $d020\n    and #0\n    ora cell\n','    lda cell\n',False)
check('indexed-read-deletion','    lda cell,x\n    and #0\n    ora other\n','    lda other\n',False)
check('physical-stack','    lda #0\n    pha\n    ora cell\n','    lda cell\n',False)
check('live-NZ','    lda #0\n    php\n    ora cell\n','    php\n    lda cell\n',False)
check('live-carry','    lda #128\n    asl\n    ora cell\n','    lda cell\n',False)
check('carry-killed','    lda #128\n    asl\n    ora cell\n    clc\n','    lda cell\n    clc\n',True)
for premise in ('closed_program','stack_unobserved','image_unobserved'):
 bad=dict(catalog);bad[premise]=False
 try:bind([head+'    lda #0\n    ora cell\n'+tail,head+'    lda cell\n'+tail],[{},{}],[{},{}],bad)
 except AssertionError:rows.append(dict(name='premise:'+premise,rejected=True))
 else:raise AssertionError(premise)
(out/'proof.json').write_text(json.dumps(dict(status='green',negative_cases=len(rows),positive_cases=len(positive),rows=rows,positive=positive,method='Independent abstract byte interpreter and staged source-aware def/use reject wrong neutral values, entries, unknown/source readers, changing A/calls, deleted real reads or stack operations, live NZ/carry and privacy failures. Positive AND/OR/XOR and genuine carry-kill controls remain.',sha256={str(p):digest(p)for p in [Path(__file__),w/'native/known_audit.py',w/'native/source_liveness.py']}),indent=2)+'\n');print(len(rows),'negative certificates;',len(positive),'positive controls')
