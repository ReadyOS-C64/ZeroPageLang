import json,sys
from pathlib import Path
sys.path.insert(0,'scripts');from optimization_report import digest
from shift_audit import audit
w=Path('build/opt-after/round175');p=w/'native/audit-mutations';p.mkdir(exist_ok=True);files=[Path(__file__),Path(__file__).with_name('shift_audit.py')];rows=[];paths=[w/'raw'/('double-'+phase+'.asm') for phase in('before','after')];texts=[p.read_text() for p in paths];files+=paths;assert audit(*texts)['proof']['packet_rewrites']==1
for name,old,new in [('unknown-high','#0\n    lda','#1\n    lda'),('live-c','    clc\n','    nop\n')]:
 mutated=[s.replace(old,new) for s in texts];assert mutated!=texts
 try:audit(*mutated)
 except AssertionError:detected=True
 else:detected=False
 assert detected,name
 for phase,text in zip(('before','after'),mutated):f=p/(name+'-'+phase+'.asm');f.write_text(text);files.append(f)
 rows.append(dict(name=name,detected=True))
mutated=[texts[0],texts[1].replace('    inx\n','    dex\n')]
try:audit(*mutated)
except AssertionError:detected=True
else:detected=False
assert detected;f=p/'wrong-high-result-after.asm';f.write_text(mutated[1]);files.append(f);rows.append(dict(name='wrong-high-result',detected=True))
for name,needle in [('omitted-push','    pha\n'),('omitted-pop','    pla\n')]:
 mutated=[texts[0],texts[1].replace(needle,'')]
 try:audit(*mutated)
 except AssertionError:detected=True
 else:detected=False
 assert detected,name
 f=p/(name+'-after.asm');f.write_text(mutated[1]);files.append(f);rows.append(dict(name=name,detected=True))
assert audit(*[(w/'raw'/('live-nz-'+phase+'.asm')).read_text() for phase in ('before','after')])['proof']['stack_packet_rewrites']==1
(p/'proof.json').write_text(json.dumps(dict(status='green',mutation_cases=len(rows),rows=rows,method='Use actual production raw outputs as the structural witness. Alter the reaching high definition or make C live in both phases, keeping their remaining text equal. Independent X/CFG proof must reject. A wrong high-byte increment or omitted hardware push/pop must also fail. Live N/Z remains valid because the retained PLA restores it.',sha256={str(f):digest(f) for f in files}),indent=2)+'\n');print('five independent shift proof corruptions rejected')
