"""Census only: exact register-transfer packet, not eligibility evidence."""
import json,re
from pathlib import Path
w=Path('build/opt-after/round208');rows=[]
pub=re.compile(r'; zeropage_private_parameter_store caller=(\w+) owner=(\w+) binding=(\w+) label=(\w+) byte=0 register=a')
for r in json.loads(Path('build/opt-after/round207/production/profile-builds.json').read_text()):
 lines=[s.strip()for s in Path(r['artifact']+'.asm').read_text().splitlines()]
 for i in range(len(lines)-11):
  if lines[i:i+2]!=['tax','tya']:continue
  m=pub.fullmatch(lines[i+2])
  if not m:continue
  caller,owner,binding,label=m.groups()
  if lines[i+3]!=f'; zeropage_private_parameter_store caller={caller} owner={owner} binding={binding} label={label} byte=1 register=x':continue
  if lines[i+4]!=f'; zeropage_inline_begin function={owner}':continue
  j=i+5
  if lines[j].startswith('; zeropage_word_low_zero '):j+=1
  if lines[j]not in('clc','sec')or lines[j+1]!='txa'or not re.fullmatch('(adc|sbc) #[0-9]+',lines[j+2])or lines[j+3:j+5]!=['tax','tya']:continue
  rows.append(dict(profile=r['compiler'],workload=r['workload'],source=r['source'],artifact=r['artifact'],line=i,group=lines[i:j+5],nominal_bytes=3,nominal_cycles_per_hit=6))
(w/'next-transfer-census.json').write_text(json.dumps(dict(candidates=rows,status='census only, not source eligibility proof'),indent=2)+'\n')
for r in rows:print(r['profile'],r['workload'],r['line'])
print(len(rows),'candidate packets')
