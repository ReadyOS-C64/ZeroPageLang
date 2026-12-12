"""Decode each deleted body load at an independently assembled address."""
import json,subprocess,sys
from pathlib import Path
if not __debug__:raise SystemExit('Verification requires assertions')
sys.path.insert(0,'scripts');from optimization_report import digest
sys.path.insert(0,'build/opt-after/round181/native');from entry_audit import audit
from assignments import symbols
w=Path('build/opt-after/round181');d=w/'load-bytes';d.mkdir(exist_ok=True);rows=[];files=[Path(__file__),w/'native/entry_audit.py',w/'corpus-before.json',w/'corpus-after.json'];totals={'direct':0,'immediate':0};opcodes={'lda':(0xad,0xa9),'ldx':(0xae,0xa2),'ldy':(0xac,0xa0)}
before=json.loads((w/'corpus-before.json').read_text());after=json.loads((w/'corpus-after.json').read_text());pairs=[(s,Path(a['artifact']),Path(after[s]['artifact']),'corpus')for s,a in before.items()if a['prg_sha256']!=after[s]['prg_sha256']]
pairs.extend([('primary-static-branch',Path('build/opt-after/round180/calls/artifacts/zeropage-static/branch/workload.prg'),w/'calls/artifacts/zeropage-static/branch/workload.prg','benchmark'),('default-static-branch',Path('build/opt-after/round180/controls-after/zeropage-default-static/branch.prg'),w/'controls-after/zeropage-default-static/branch.prg','benchmark')])
for index,(source,old,new,kind)in enumerate(pairs):
 texts=[Path(str(p)+'.asm').read_text()for p in(old,new)];plans=audit(*texts)['entry_plans'];labels={p['old_line']:'zeropage_r181_decoded_'+str(k)for k,p in enumerate(plans)};annotated=d/(str(index)+'.asm');image=d/(str(index)+'.prg');lines=[]
 for k,line in enumerate(texts[0].splitlines()):
  if k in labels:lines.append(labels[k]+':')
  lines.append(line)
 annotated.write_text('\n'.join(lines)+'\n');command=['../zeropage-tooling/bin/64tass','--cbm-prg','--vice-labels','-l',str(image)+'.labels','-o',str(image),str(annotated)];q=subprocess.run(command,capture_output=True,text=True);log=d/(str(index)+'.log');log.write_text(q.stdout+q.stderr);q.check_returncode();assert image.read_bytes()==old.read_bytes()
 payload=old.read_bytes();origin=int.from_bytes(payload[:2],'little');labs=symbols(image);deleted=[]
 for plan in plans:
  immediate=plan['operand'].startswith('#');width=2 if immediate else 3;pc=labs[labels[plan['old_line']]];opcode=payload[2+pc-origin];assert opcode==opcodes[plan['op']][immediate],(source,plan,pc,opcode)
  totals['immediate'if immediate else'direct']+=1;deleted.append(dict(line=plan['old_line'],pc=pc,opcode=opcode,width=width))
 delta=new.stat().st_size-old.stat().st_size;assert sum(r['width']for r in deleted)==-delta,(source,deleted,delta)
 rows.append(dict(source=source,kind=kind,deleted=deleted,decoded_bytes=-delta,prg_delta=delta));files.extend([old,new,*[Path(str(p)+s)for p in(old,new)for s in('.asm','.labels','.zpmap.json')],annotated,image,Path(str(image)+'.labels'),log])
proof=dict(status='green',programs=len(rows),loads=sum(totals.values()),load_kinds=totals,corpus_decoded_bytes=sum(r['decoded_bytes']for r in rows if r['kind']=='corpus'),benchmark_decoded_bytes=sum(r['decoded_bytes']for r in rows if r['kind']=='benchmark'),rows=rows,method='Add test-only labels immediately before every deleted instruction, independently reassemble the old stream, and require byte-for-byte equality with its frozen real PRG. Decode each actual opcode/address and its absolute/immediate width. Require the sum to equal each program assembled size delta. No inferred entry offset, data allocation or padding contribution; benchmark and corpus totals remain separate.',sha256={str(p):digest(p)for p in files})
(w/'load-bytes.json').write_text(json.dumps(proof,indent=2)+'\n');print(totals,'actual load widths account for all corpus and benchmark size deltas')
