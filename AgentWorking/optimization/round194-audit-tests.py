"""Adversarial independent lifetime/flag/source certificate controls."""
import json,sys
from pathlib import Path
sys.path.insert(0,'scripts');from optimization_report import digest
sys.path.insert(0,'build/opt-after/round194/native');from hardware_audit import shape,bind
w=Path('build/opt-after/round194');out=w/'audit-tests';out.mkdir(exist_ok=True)
head='; zeropage_section_begin owner=function:f kind=code\nf:\n';tail='    rts\n; zeropage_section_end owner=function:f kind=code\n'
rows=[];positive=[]
for asm in sorted((w/'primitive').glob('*-before.asm')):
 other=asm.with_name(asm.name.replace('-before','-after'));r=shape(asm.read_text(),other.read_text());assert r['changed'];positive.append(dict(source=str(asm),after=str(other),packets=len(r['packets'])))
def reject(name,before,after):
 try:shape(head+before+tail,head+after+tail)
 except (AssertionError,KeyError)as e:rows.append(dict(name=name,rejected=True,reason=str(e)))
 else:raise AssertionError(('bad lifetime accepted',name))
for body in ['tsx','txs','php','plp','jsr f','lda #0','sta cell','ldx $100','ldx cell','ldx (cell),y','entry:','bne f','; zeropage_private_parameter_store caller=main owner=f binding=v label=f_v byte=0 register=a','; unknown']:
 reject('body:'+body,'    pha\n    '+body+'\n    pla\n','    '+body+'\n')
for bad in ['ora #1','and #254','eor #1']:
 reject('nonidentity:'+bad,'    lda #7\n    pha\n    txa\n    '+bad+'\n    tax\n    pla\n','    lda #7\n')
reject('missing-NZ-fix','    cmp #0\n    pha\n    pla\n','    cmp #0\n')
reject('mutual-removed-kills','    cmp #0\n    pha\n    pla\n    pha\n    pla\n','    cmp #0\n')
reject('changed-fix','    cmp #0\n    pha\n    pla\n','    cmp #0\n    ora #1\n')
before=head+'    lda #7\n    pha\n    pla\n'+tail;after=head+'    lda #7\n'+tail
for premise in ['closed_program','stack_unobserved','image_unobserved']:
 catalog=dict(closed_program=True,stack_unobserved=True,image_unobserved=True);catalog[premise]=False
 try:bind([before,after],[{},{}],[{},{}],catalog)
 except AssertionError:rows.append(dict(name='premise:'+premise,rejected=True))
 else:raise AssertionError(('bad image contract accepted',premise))
r=dict(status='green',negative_cases=len(rows),positive_families=len(positive),rows=rows,positive=positive,method='Actual pass-generated primitive pairs are positive controls. Invalid packet bodies, changed neutral operations, missing NZ restoration (including consecutive removed kills), public/observer premises and changed flag fixes reject independently.',sha256={str(p):digest(p)for p in [Path(__file__),w/'native/hardware_audit.py',*[p for row in positive for p in map(Path,[row['source'],row['after']])]]})
(out/'proof.json').write_text(json.dumps(r,indent=2)+'\n');print(len(rows),'negative certificates;',len(positive),'actual positive families')
