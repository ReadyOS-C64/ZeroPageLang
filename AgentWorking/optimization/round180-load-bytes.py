"""Supplement R180 with actual binary widths at every deleted function entry."""
import json,re,sys
from pathlib import Path
sys.path.insert(0,'scripts');from optimization_report import digest
sys.path.insert(0,'build/opt-after/round180/native');from entry_audit import audit
w=Path('build/opt-after/round180');out=Path('AgentWorking/optimization');record=out/'round180-private-entry-loads.json';r=json.loads(record.read_text());a=json.loads((w/'corpus-before.json').read_text());b=json.loads((w/'corpus-after.json').read_text());rows=[];files=[Path(__file__),record,w/'corpus-before.json',w/'corpus-after.json',w/'native/entry_audit.py'];totals={'direct':0,'immediate':0}
opcodes={'lda':(0xad,0xa9),'ldx':(0xae,0xa2),'ldy':(0xac,0xa0)}
for source,delta in r['changed'].items():
 images=[Path(x[source]['artifact'])for x in(a,b)];texts=[Path(str(p)+'.asm').read_text()for p in images];plans=audit(*texts)['entry_plans'];sizes=[];labs=[];payloads=[];origins=[]
 for p in images:
  data=p.read_bytes();origins.append(int.from_bytes(data[:2],'little'));payloads.append(data[2:]);labs.append({m[2]:int(m[1],16)for l in Path(str(p)+'.labels').read_text().splitlines()if(m:=re.fullmatch(r'al ([0-9a-fA-F]+) \.(.+)',l))});files.extend(Path(str(p)+s)for s in('','.asm','.labels','.zpmap.json'))
 for plan in plans:
  immediate=plan['operand'].startswith('#');width=2 if immediate else 3;pc=labs[0][plan['owner']];index=pc-origins[0];opcode=payloads[0][index];assert opcode==opcodes[plan['op']][immediate]
  assert payloads[0][index+width]==payloads[1][labs[1][plan['owner']]-origins[1]]
  totals['immediate'if immediate else'direct']+=1;sizes.append(width)
 assert sum(sizes)==-delta['bytes'],(source,sizes,delta)
 rows.append(dict(source=source,deleted_loads=len(plans),decoded_bytes=sum(sizes),prg_byte_delta=delta['bytes']))
assert totals=={'direct':87,'immediate':11}and sum(row['decoded_bytes']for row in rows)==283
proof=dict(status='green',programs=len(rows),loads=98,load_kinds=totals,decoded_code_bytes=283,rows=rows,method='Decode the real pre-optimization opcode at every selected private function entry; require its actual absolute/immediate encoding and the retained next opcode at the new entry. Sum actual widths separately for each program and require exact agreement with its assembled PRG size delta. All283 saved bytes are instruction bytes; no data allocation or padding change contributes. This supplements the immutable R180 record without modifying it.',sha256={str(p):digest(p)for p in files})
outputs={'round180-load-bytes.json':json.dumps(proof,indent=2)+'\n','round180-load-bytes.py':Path(__file__).read_text()}
for name,text in outputs.items():
 p=out/name
 if p.exists():assert p.read_text()==text
 else:p.write_text(text)
print('decoded87 absolute and11 immediate deleted loads:283 code bytes, zero allocation/padding contribution')
