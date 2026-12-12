import copy,json,sys
from pathlib import Path
sys.path.insert(0,'scripts');from optimization_report import digest
from shift_audit import audit
from allocation import audit as allocations
from assignments import symbols
w=Path('build/opt-after/round176');n=w/'native';p=n/'audit-mutations';p.mkdir(exist_ok=True);files=[Path(__file__),n/'shift_audit.py',n/'allocation.py'];paths=[w/'raw'/('x-'+phase+'.asm')for phase in('before','after')];texts=[q.read_text()for q in paths];files+=paths;assert audit(*texts)['proof']['scratch_reload_removals']==1
cases=[('wrong-register',[s.replace('    stx tmp\n','    sty tmp\n')for s in texts]),('live-nz',[s.replace('    ora #0\n','    nop\n')for s in texts]),('wrong-byte',[texts[0].replace('    ldx tmp\n','    ldx tmp+1\n'),texts[1]]),('missing-store',[texts[0],texts[1].replace('    stx tmp\n','')]),('extra-instruction',[texts[0],texts[1].replace('    rts\n','    nop\n    rts\n')])];rows=[]
for name,values in cases:
 try:audit(*values)
 except AssertionError:detected=True
 else:detected=False
 assert detected,name
 for phase,text in zip(('before','after'),values):q=p/(name+'-'+phase+'.asm');q.write_text(text);files.append(q)
 rows.append(dict(name=name,detected=True))
images=[w/'public'/('static-'+phase+'.prg')for phase in('before','after')];ts=[Path(str(q)+'.asm').read_text()for q in images];labs=[symbols(q)for q in images];maps=[json.loads(Path(str(q)+'.zpmap.json').read_text())for q in images]
for m in maps:
 for section in m['sections']:
  if section['kind']=='scratch':section['kind']='static_frame';section['owner']='function:forged'
try:allocations(ts,labs,maps)
except AssertionError:detected=True
else:detected=False
assert detected;rows.append(dict(name='unowned-storage',detected=True));q=p/'unowned-maps.json';q.write_text(json.dumps(maps,indent=2)+'\n');files.append(q)
for image in images:files.extend(Path(str(image)+s)for s in('','.asm','.labels','.zpmap.json'))
(p/'proof.json').write_text(json.dumps(dict(status='green',mutation_cases=len(rows),rows=rows,method='Actual emitted raw reload and complete public image witnesses. Reject changed register/byte, live NZ, omitted actual store, extra instruction and fabricated non-compiler storage ownership. No exact edit or ownership proof is inferred from file size.',sha256={str(f):digest(f)for f in files}),indent=2)+'\n');print('six independent reload proof corruptions rejected')
