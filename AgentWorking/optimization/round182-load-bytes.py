"""Locate/decode both sides of every certified actual transfer replacement."""
import json,subprocess,sys
from pathlib import Path
if not __debug__:raise SystemExit('Verification requires assertions')
sys.path.insert(0,'scripts');from optimization_report import digest
sys.path.insert(0,'build/opt-after/round182/native');from entry_audit import audit
from assignments import symbols
w=Path('build/opt-after/round182');d=w/'load-bytes';d.mkdir(exist_ok=True);files=[Path(__file__),w/'native/entry_audit.py',w/'corpus-before.json',w/'corpus-after.json'];rows=[];totals={'direct':0,'immediate':0};old_codes={'lda':(0xad,0xa9),'ldx':(0xae,0xa2),'ldy':(0xac,0xa0)};new_codes={'tax':0xaa,'tay':0xa8,'txa':0x8a,'tya':0x98}
before=json.loads((w/'corpus-before.json').read_text());after=json.loads((w/'corpus-after.json').read_text());pairs=[(s,Path(a['artifact']),Path(after[s]['artifact']),'corpus')for s,a in before.items()if a['prg_sha256']!=after[s]['prg_sha256']];pairs.append(('default-static-branch',Path('build/opt-after/round181/controls-after/zeropage-default-static/branch.prg'),w/'controls-after/zeropage-default-static/branch.prg','benchmark'))
for index,(source,old,new,kind)in enumerate(pairs):
 images=[old,new];texts=[Path(str(p)+'.asm').read_text()for p in images];plans=audit(*texts)['entry_plans'];names={p['old_line']:'zeropage_r182_decoded_'+str(k)for k,p in enumerate(plans)};decoded=[]
 for phase,(image,text)in enumerate(zip(images,texts,strict=True)):
  annotated=d/(f'{index}-{phase}.asm');binary=d/(f'{index}-{phase}.prg');lines=[]
  for k,line in enumerate(text.splitlines()):
   if k in names:lines.append(names[k]+':')
   lines.append(line)
  annotated.write_text('\n'.join(lines)+'\n');q=subprocess.run(['../zeropage-tooling/bin/64tass','--m65xx','--cbm-prg','--vice-labels','-l',str(binary)+'.labels','-o',str(binary),str(annotated)],capture_output=True,text=True);log=d/(f'{index}-{phase}.log');log.write_text(q.stdout+q.stderr);q.check_returncode();assert binary.read_bytes()==image.read_bytes();labs=symbols(binary);data=image.read_bytes();origin=int.from_bytes(data[:2],'little');actual=[]
  for p in plans:
   immediate=p['operand'].startswith('#');pc=labs[names[p['old_line']]];opcode=data[2+pc-origin];expect=new_codes[p['replacement']]if phase else old_codes[p['original_op']][immediate];assert opcode==expect,(source,p,phase,pc,opcode,expect);actual.append(dict(pc=pc,opcode=opcode,width=1 if phase else(2 if immediate else 3)))
   if not phase:totals['immediate'if immediate else'direct']+=1
  decoded.append(actual);files.extend([image,Path(str(image)+'.asm'),Path(str(image)+'.labels'),Path(str(image)+'.zpmap.json'),annotated,binary,Path(str(binary)+'.labels'),log])
 saved=sum(a['width']-b['width']for a,b in zip(*decoded,strict=True));assert old.stat().st_size-new.stat().st_size==saved
 rows.append(dict(source=source,kind=kind,replacements=len(plans),decoded=decoded,saved_bytes=saved))
proof=dict(status='green',programs=len(rows),transfers=sum(totals.values()),old_load_kinds=totals,corpus_saved_bytes=sum(r['saved_bytes']for r in rows if r['kind']=='corpus'),benchmark_saved_bytes=sum(r['saved_bytes']for r in rows if r['kind']=='benchmark'),rows=rows,method='Add test-only labels immediately before every selected old load and new transfer. Reassemble BOTH phases byte-identically to their real frozen PRGs and decode actual opcodes/widths at those addresses. Require each program size delta to equal the old2/3byte load minus real1byte transfer widths. No allocation or padding saving is inferred; benchmark and corpus totals are separate.',sha256={str(p):digest(p)for p in files})
(w/'load-bytes.json').write_text(json.dumps(proof,indent=2)+'\n');print(totals,'real load-to-transfer widths account for every size delta')
