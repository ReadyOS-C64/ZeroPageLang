"""Potential high-byte X operands; a lexical census, not an available-value proof."""
import json,re
from pathlib import Path
w=Path('build/opt-after/round210');rows=[]
for r in json.loads((w/'production/profile-builds.json').read_text()):
 lines=[s.strip()for s in Path(r['artifact']+'.asm').read_text().splitlines()]
 for i in range(len(lines)-2):
  left=re.fullmatch(r'lda (\w+)\+1',lines[i]);op=re.fullmatch(r'(adc|and|ora|eor) (\w+)\+1',lines[i+1])
  if not left or not op:continue
  for k in range(i-1,max(-1,i-20),-1):
   if lines[k]=='stx '+op[2]+'+1':
    rows.append(dict(profile=r['compiler'],workload=r['workload'],source=r['source'],artifact=r['artifact'],line=i,left=left[1],right=op[2],op=op[1],code=lines[max(0,k-3):i+4],nominal_code_bytes_saved=2,nominal_cycles_per_hit=2));break
   if re.match(r'(ldx|tax|inx|dex|tsx|plx|jsr|jmp|b[a-z]{2})\b',lines[k])or lines[k].endswith(':'):break
(w/'next-cross-x-census.json').write_text(json.dumps(dict(status='census only; full available-byte/ordinary source/consumer/alias proof required',rows=rows),indent=2)+'\n');print([(r['profile'],r['workload'],r['right'])for r in rows])
