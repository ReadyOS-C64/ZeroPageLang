"""Decode actual removed B1 instructions after byte-identical reassembly."""
import json,re,subprocess,sys
from pathlib import Path
if not __debug__:raise SystemExit('Verification requires assertions')
sys.path.insert(0,'scripts');from optimization_report import digest
sys.path.insert(0,'build/opt-after/round183/native');from entry_audit import audit
from assignments import symbols
from arena_addresses import Proof
w=Path('build/opt-after/round183');d=w/'load-bytes';d.mkdir(exist_ok=True);files=[Path(__file__),w/'native/entry_audit.py',w/'native/arena_addresses.py',w/'corpus-before.json',w/'corpus-after.json'];rows=[]
a=json.loads((w/'corpus-before.json').read_text());b=json.loads((w/'corpus-after.json').read_text());pairs=[(s,Path(r['artifact']),Path(b[s]['artifact']),'corpus')for s,r in a.items()if r['prg_sha256']!=b[s]['prg_sha256']]
pairs.extend([('primary-stack-branch',Path('build/opt-after/round182/calls/artifacts/zeropage-stack/branch/workload.prg'),w/'calls/artifacts/zeropage-stack/branch/workload.prg','benchmark'),('default-stack-branch',Path('build/opt-after/round182/controls-after/zeropage-default-stack/branch.prg'),w/'controls-after/zeropage-default-stack/branch.prg','benchmark')])
for index,(source,old,new,kind)in enumerate(pairs):
 texts=[Path(str(p)+'.asm').read_text()for p in(old,new)];plans=audit(*texts)['entry_plans'];names={p['old_line']:'zeropage_r183_decoded_'+str(k)for k,p in enumerate(plans)};asm=d/(str(index)+'.asm');image=d/(str(index)+'.prg');lines=[]
 for i,line in enumerate(texts[0].splitlines()):
  if i in names:lines.append(names[i]+':')
  lines.append(line)
 asm.write_text('\n'.join(lines)+'\n');q=subprocess.run(['../zeropage-tooling/bin/64tass','--m65xx','--cbm-prg','--vice-labels','-l',str(image)+'.labels','-o',str(image),str(asm)],capture_output=True,text=True);log=d/(str(index)+'.log');log.write_text(q.stdout+q.stderr);q.check_returncode();assert image.read_bytes()==old.read_bytes();labs=symbols(image);data=old.read_bytes();origin=int.from_bytes(data[:2],'little');machine=Proof(texts[0],symbols(old));decoded=[]
 for plan in plans:
  pc=labs[names[plan['old_line']]];offset=pc-origin+2;ptr=re.fullmatch(r'\((\w+)\),y',plan['operand'])[1];assert data[offset]==0xb1 and data[offset+1]==machine.labels[ptr]
  decoded.append(dict(pc=pc,opcode=data[offset],pointer=data[offset+1],width=2,line=plan['old_line']))
 saved=sum(p['width']for p in decoded);assert old.stat().st_size-new.stat().st_size==saved
 rows.append(dict(source=source,kind=kind,deleted=decoded,saved_bytes=saved));files.extend([old,new,*[Path(str(p)+s)for p in(old,new)for s in('.asm','.labels','.zpmap.json')],asm,image,Path(str(image)+'.labels'),log])
proof=dict(status='green',programs=len(rows),reads=sum(len(r['deleted'])for r in rows),corpus_saved_bytes=sum(r['saved_bytes']for r in rows if r['kind']=='corpus'),benchmark_saved_bytes=sum(r['saved_bytes']for r in rows if r['kind']=='benchmark'),rows=rows,method='Add test-only labels immediately before every omitted old instruction, reassemble byte-identically to its frozen PRG, then decode real B1 (zp),Y opcode and actual pointer byte from checked literal/alias equates. Each two-byte width sum must equal that program actual PRG delta. Structural edit certificate retains every other raw line including all Y setup; no data or padding saving is inferred. Corpus and benchmark totals are separate.',sha256={str(p):digest(p)for p in files})
(w/'load-bytes.json').write_text(json.dumps(proof,indent=2)+'\n');print('decoded',proof['reads'],'actual two-byte B1 reads; code widths account for every byte')
