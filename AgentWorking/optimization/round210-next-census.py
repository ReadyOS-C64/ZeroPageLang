"""Census additional pure inline transfers and subsequent carry fusion; not production proof."""
import json,re
from pathlib import Path
w=Path('build/opt-after/round210');transfers=[];carry=[]
for r in json.loads((w/'production/profile-builds.json').read_text()):
 raw=Path(r['artifact']+'.asm').read_text().splitlines();lines=[s.strip()for s in raw]
 for i,s in enumerate(lines):
  if s!='tax'or i+11>=len(lines)or lines[i+1]!='tya':continue
  m=re.fullmatch(r'; zeropage_private_parameter_store caller=(\w+) owner=(\w+) binding=(\w+) label=(\w+) byte=0 register=a',lines[i+2])
  if not m:continue
  caller,owner,binding,label=m.groups()
  if lines[i+3]!=f'; zeropage_private_parameter_store caller={caller} owner={owner} binding={binding} label={label} byte=1 register=x'or lines[i+4]!=f'; zeropage_inline_begin function={owner}':continue
  if re.fullmatch(r'; zeropage_word_low_zero immediate=\d+ op=add',lines[i+5])and lines[i+6:i+9]==['clc','tay','txa']and re.fullmatch(r'adc #\d+',lines[i+9])and lines[i+10:i+12]==['tax','tya']:transfers.append(dict(profile=r['compiler'],workload=r['workload'],artifact=r['artifact'],source=r['source'],line=i,group=lines[i:i+12],nominal_bytes=4,nominal_cycles_per_hit=8))
 for i,s in enumerate(lines):
  if not s.startswith('; zeropage_private_parameter_store ')or not s.endswith('byte=0 register=y')or i<8 or i+8>=len(lines):continue
  if not lines[i+1].startswith('; zeropage_private_parameter_store ')or not lines[i+1].endswith('byte=1 register=a'):continue
  if not re.fullmatch(r'; zeropage_word_low_zero immediate=\d+ op=add',lines[i+3]):continue
  if lines[i-4]not in('txa','lda #0')or lines[i-3]!='adc #0'or lines[i-5]!='tay'or lines[i-2:i]!=['; zeropage_value_cleanup inline_word_transfer']*2:continue
  if lines[i+4]!='clc':continue
  j=i+5
  while j<len(lines)and lines[j]=='; zeropage_value_cleanup inline_word_transfer':j+=1
  if j==i+5 or not re.fullmatch(r'adc #\d+',lines[j])or lines[j+1:j+3]!=['tax','tya']:continue
  prefix=lines[max(0,i-12):i];xzero=lines[i-4]=='txa';carry.append(dict(profile=r['compiler'],workload=r['workload'],artifact=r['artifact'],source=r['source'],line=i,high_zero_producer=lines[i-4],prefix=prefix,group=lines[i:j+3],nominal_bytes=4 if xzero else 3,nominal_cycles_per_hit=6 if xzero else 4,requires='Independent complete u16 high byte from actual carry, exact zero-high producer/liveness, source consumer support/barriers and decimal/flags proof; conditional X-load removal not yet proved.'))
(w/'next-carry-census.json').write_text(json.dumps(dict(status='census only; no claimed shipped gains',additional_tay_transfer_packets=transfers,carry_fusion_packets=carry),indent=2)+'\n');print('additional TAY packets',[(r['profile'],r['workload'])for r in transfers]);print('carry packets',[(r['profile'],r['workload'],r['high_zero_producer'])for r in carry])
