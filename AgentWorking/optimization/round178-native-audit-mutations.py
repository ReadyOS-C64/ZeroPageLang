import json,sys
from pathlib import Path
sys.path.insert(0,'scripts');from optimization_report import digest
from shift_audit import audit
w=Path('build/opt-after/round178');n=w/'native';p=n/'audit-mutations';p.mkdir(exist_ok=True);files=[Path(__file__),n/'shift_audit.py'];rows=[]
def witness(name):
 paths=[w/'raw'/(name+'-'+phase+'.asm')for phase in('before','after')];files.extend(paths);return [p.read_text()for p in paths]
base=witness('known-mask');unknown=witness('unknown-mask-shift');assert audit(*base)['proof']['mask_bridge_removals']==1;assert audit(*unknown)['proof']['bounded_packet_rewrites']==1
cases=[('unknown-input-high',[s.replace('ldx #0','ldx $c101')for s in base]),('nonzero-input-high',[s.replace('ldx #0','ldx #1')for s in base]),('nonzero-clear-mask',[s.replace('and #0','and #1')for s in base]),('new-entry',[s.replace('    pha\n','joined:\n    pha\n',1)for s in base]),('omitted-push',[base[0],base[1].replace('    pha\n','')]),('omitted-pop',[base[0],base[1].replace('    pla\n','')]),('unknown-low-bound',[s.replace('and #127','and #255')for s in unknown]),('wrong-retained-high-clear',[s.replace('and #0','and #1')for s in unknown]),('unproved-instruction',[base[0],base[1].replace('    rts\n','    nop\n    rts\n')])]
for name,values in cases:
 try:audit(*values)
 except AssertionError:detected=True
 else:detected=False
 assert detected,name
 for phase,text in zip(('before','after'),values):f=p/(name+'-'+phase+'.asm');f.write_text(text);files.append(f)
 rows.append(dict(name=name,detected=True))
(p/'proof.json').write_text(json.dumps(dict(status='green',mutation_cases=len(rows),rows=rows,method='Actual known-X mask and unknown-word bounded-shift witnesses. Independent reaching-definition/exact-edit proof rejects removing a high clear with unknown/nonzero input X, a wrong mask, new entry, missing physical stack operation, missing A bound, altered retained high clear and unrelated instruction edits. It explicitly allows learning output X0 from a retained AND0 with unknown input; it never equates that fact with permission to delete the clear.',sha256={str(f):digest(f)for f in files}),indent=2)+'\n');print('nine mask and word-bound corruptions rejected')
