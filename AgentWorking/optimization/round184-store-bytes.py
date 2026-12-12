"""Decode actual removed pointer-byte stores after byte-identical reassembly."""
import json,re,subprocess,sys
from pathlib import Path
if not __debug__:raise SystemExit('Verification requires assertions')
sys.path.insert(0,'scripts');from optimization_report import digest
sys.path.insert(0,'build/opt-after/round184/native');from entry_audit import audit
from assignments import symbols
from arena_addresses import Proof
w=Path('build/opt-after/round184');d=w/'store-bytes';d.mkdir(exist_ok=True);files=[Path(__file__),w/'native/entry_audit.py',w/'native/arena_addresses.py',w/'corpus-before.json',w/'corpus-after.json'];rows=[]
a=json.loads((w/'corpus-before.json').read_text());b=json.loads((w/'corpus-after.json').read_text());pairs=[(s,Path(r['artifact']),Path(b[s]['artifact']),'corpus')for s,r in a.items()if r['prg_sha256']!=b[s]['prg_sha256']]
for profile,left,right in (
 ('primary',Path('build/opt-after/round183/calls/zeropage-builds.json'),w/'calls/zeropage-builds.json'),
 ('default',w/'controls-before-builds.json',w/'controls-after-builds.json'),
 ('expression',Path('build/opt-after/round183/expressions-after/expression-builds.json'),w/'expressions-after/expression-builds.json')):
 for old,new in zip(json.loads(left.read_text()),json.loads(right.read_text()),strict=True):
  if old['files']['workload.prg']!=new['files']['workload.prg']:pairs.append((profile+'-'+old['compiler']+'-'+old['workload'],Path(old['artifact']),Path(new['artifact']),'benchmark'))
 files.extend((left,right))
for index,(source,old,new,kind)in enumerate(pairs):
 texts=[Path(str(p)+'.asm').read_text()for p in(old,new)];plans=audit(*texts)['entry_plans'];names={p['old_line']:'zeropage_r183_decoded_'+str(k)for k,p in enumerate(plans)};asm=d/(str(index)+'.asm');image=d/(str(index)+'.prg');lines=[]
 for i,line in enumerate(texts[0].splitlines()):
  if i in names:lines.append(names[i]+':')
  lines.append(line)
 asm.write_text('\n'.join(lines)+'\n');q=subprocess.run(['../zeropage-tooling/bin/64tass','--m65xx','--cbm-prg','--vice-labels','-l',str(image)+'.labels','-o',str(image),str(asm)],capture_output=True,text=True);log=d/(str(index)+'.log');log.write_text(q.stdout+q.stderr);q.check_returncode();assert image.read_bytes()==old.read_bytes();labs=symbols(image);data=old.read_bytes();origin=int.from_bytes(data[:2],'little');machine=Proof(texts[0],symbols(old));decoded=[]
 for plan in plans:
  pc=labs[names[plan['old_line']]];offset=pc-origin+2
  m=re.fullmatch(r'(zeropage_stack_(?:sp|fp))(?:\+([01]))?',plan['operand']);assert m
  address=machine.labels[m[1]]+int(m[2]or 0);instruction=texts[0].splitlines()[plan['old_line']].strip().split()[0];opcode={'sta':0x85,'stx':0x86,'sty':0x84}[instruction]
  assert 2<=address<=255 and data[offset]==opcode and data[offset+1]==address
  decoded.append(dict(pc=pc,opcode=opcode,address=address,width=2,line=plan['old_line']))
 saved=sum(p['width']for p in decoded);assert old.stat().st_size-new.stat().st_size==saved
 rows.append(dict(source=source,kind=kind,deleted=decoded,saved_bytes=saved));files.extend([old,new,*[Path(str(p)+s)for p in(old,new)for s in('.asm','.labels','.zpmap.json')],asm,image,Path(str(image)+'.labels'),log])
proof=dict(status='green',programs=len(rows),stores=sum(len(r['deleted'])for r in rows),corpus_saved_bytes=sum(r['saved_bytes']for r in rows if r['kind']=='corpus'),benchmark_saved_bytes=sum(r['saved_bytes']for r in rows if r['kind']=='benchmark'),rows=rows,method='Add test-only labels at each omitted direct SP/FP store, reassemble byte-identically, decode actual 85/86/84 zero-page STA/STX/STY and actual field addresses. Exact two-byte widths must account for each complete PRG delta. Every producer, label, data byte and other instruction is retained by the independent edit grammar. Corpus and benchmark totals are separate.',sha256={str(p):digest(p)for p in files})
(w/'store-bytes.json').write_text(json.dumps(proof,indent=2)+'\n');print('decoded',proof['stores'],'actual two-byte pointer stores; code widths account for every byte')
