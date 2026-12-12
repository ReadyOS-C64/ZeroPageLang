import json,sys
from pathlib import Path
sys.path.insert(0,'scripts');from optimization_report import digest
from shift_audit import audit
w=Path('build/opt-after/round177');n=w/'native';p=n/'audit-mutations';p.mkdir(exist_ok=True);files=[Path(__file__),n/'shift_audit.py'];rows=[]
def witness(name):
 paths=[w/'raw'/(name+'-'+phase+'.asm')for phase in('before','after')];files.extend(paths);return [p.read_text()for p in paths]
base=witness('and-stack');right=witness('lsr-stack');bridge=witness('bridge-stack');assert audit(*base)['proof']['bounded_packet_rewrites']==1
cases=[('unknown-low',[s.replace('and #127','and #255')for s in base]),('unknown-high',[s.replace('ldx #0','ldx $c101')for s in base]),('memory-right-shift',[s.replace('    lsr\n','    lsr $c101\n')for s in right]),('nonzero-bridge-high',[s.replace('and #0','and #1')for s in bridge]),('bridge-event',[s.replace('    and #0\n','; zeropage_private_local_store owner=main binding=x label=main_x byte=0 register=a\n    and #0\n')for s in bridge]),('new-entry',[s.replace('    asl\n','joined:\n    asl\n')for s in base]),('omitted-push',[base[0],base[1].replace('    pha\n','')]),('omitted-pop',[base[0],base[1].replace('    pla\n','')]),('unproved-instruction',[base[0],base[1].replace('    rts\n','    nop\n    rts\n')])]
for name,values in cases:
 try:audit(*values)
 except AssertionError:detected=True
 else:detected=False
 assert detected,name
 for phase,text in zip(('before','after'),values):f=p/(name+'-'+phase+'.asm');f.write_text(text);files.append(f)
 rows.append(dict(name=name,detected=True))
(p/'proof.json').write_text(json.dumps(dict(status='green',mutation_cases=len(rows),rows=rows,method='Actual production raw witnesses. Independent bound/exact edit proof rejects unknown low/high, memory LSR, altered high-clearing bridge, source events and new control entries, omitted actual PHA/PLA operations and unrelated code edits. Live flags are supported positively; no dead-flag requirement is substituted for full flag equivalence.',sha256={str(f):digest(f)for f in files}),indent=2)+'\n');print('nine independent bounded-shift corruptions rejected')
