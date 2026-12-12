"""Reject malformed exact edits, logical contexts and closed bodies independently."""
import json,sys
from pathlib import Path
from audit import shape,contexts
sys.path.insert(0,'scripts');from optimization_report import digest
w=Path('build/opt-after/round200');out=w/'bisim';cert=json.loads((out/'zeropage-static-nested-certificate.json').read_text());old,new=[Path(str(p)+'.asm').read_text()for p in cert['images']];assert shape(old,new)['plans'];p=cert['plans'][0];body=old.splitlines()[p['body_first']:p['body_end']];label=next(s.strip()[:-1]for s in body if s.strip().endswith(':'));rows=[]
def reject(name,a,b):
 try:shape(a,b)
 except(AssertionError,KeyError):rows.append(name);return
 raise AssertionError(('accepted negative',name))
reject('body-instruction-edited',old,new.replace('    asl','    lsr',1))
reject('missing-inline-begin',old,new.replace('; zeropage_inline_begin function='+p['name'],'',1))
reject('wrong-inline-end',old,new.replace('; zeropage_inline_end function='+p['name'],'; zeropage_inline_end function=wrong',1))
reject('outside-interior-entry',old+'\n    jmp '+label+'\n',new+'\n    jmp '+label+'\n')
reject('address-taken-interior',old+'\n.word '+label+'\n',new+'\n.word '+label+'\n')
reject('extra-call-site',old+'\n    jsr '+p['name']+'\n',new+'\n    jsr '+p['name']+'\n')
# Every prohibited physical operation is present in both sides, so rejection
# must be the independent moved-body admission, rather than token mismatch.
needle=next(s for s in body if s.strip()=='clc')
for op in('pha','pla','php','plp','tsx','txs','sei','cli','sed','cld','rts','rti','brk','jsr main'):
 a=old.replace(needle,needle+'\n    '+op,1);b=new.replace(needle,needle+'\n    '+op,1);reject('moved-'+op.replace(' ','-'),a,b)
for name,text in [('stray-end','; zeropage_inline_end function=x\n'),('unclosed','; zeropage_section_begin owner=function:main kind=code\nmain:\n; zeropage_inline_begin function=x\n; zeropage_section_end owner=function:main kind=code\n'),('wrong-source-owner','; zeropage_section_begin owner=function:main kind=code\nmain:\n; zeropage_inline_begin function=x\n; zeropage_private_local_store owner=main binding=v label=main_v byte=0 register=a\n; zeropage_inline_end function=x\n; zeropage_section_end owner=function:main kind=code\n')]:
 try:contexts(text.splitlines())
 except AssertionError:rows.append(name);continue
 raise AssertionError(('accepted logical context',name))
(out/'static-negatives.json').write_text(json.dumps(dict(status='green',negative_cases=len(rows),rows=rows,sha256={str(p):digest(p)for p in[Path(__file__),out/'audit.py',*[Path(str(p)+'.asm')for p in cert['images']]]}),indent=2)+'\n');print(len(rows),'negative cases green')
