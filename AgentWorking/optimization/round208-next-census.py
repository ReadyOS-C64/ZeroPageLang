"""Count surviving readonly snapshot loads and immediate-transfer variants; hypotheses only."""
import json,re
from pathlib import Path
w=Path('build/opt-after/round208');rows=[];literal=[]
for r in json.loads((w/'production/profile-builds.json').read_text()):
 s=Path(r['artifact']+'.asm').read_text();lines=[x.strip()for x in s.splitlines()];aliases={m[4]:dict(owner=m[2],binding=m[3],actual=m[5])for m in re.finditer(r'; zeropage_readonly_parameter_alias caller=(\w+) owner=(\w+) binding=(\w+) label=(\w+) actual=(\w+) width=2(?:\s|$)',s)}
 for i in range(len(lines)-7):
  if re.fullmatch(r'ldx #\d+',lines[i])and lines[i+1]=='tya'and lines[i+2].startswith('; zeropage_private_parameter_store '):literal.append(dict(profile=r['compiler'],workload=r['workload'],line=i,group=lines[i:i+12]))
  m=re.fullmatch(r'ldx (\w+)\+1',lines[i]);pub=re.fullmatch(r'; zeropage_private_parameter_store caller=(\w+) owner=(\w+) binding=(\w+) label=(\w+) byte=0 register=a',lines[i+2])
  if not m or lines[i+1]!='lda '+m[1]or not pub or pub[4]not in aliases:continue
  caller,owner,binding,label=pub.groups();a=aliases[label]
  if(a['owner'],a['binding'],a['actual'])!=(owner,binding,m[1]):continue
  if lines[i+3]!=f'; zeropage_private_parameter_store caller={caller} owner={owner} binding={binding} label={label} byte=1 register=x':continue
  if not re.fullmatch(r'ldx #\d+',lines[i+4])or not re.fullmatch(r'lda \w+',lines[i+5]):continue
  rows.append(dict(profile=r['compiler'],workload=r['workload'],source=r['source'],artifact=r['artifact'],line=i,original_formal=label,actual=a['actual'],nominal_code_bytes=6,nominal_cycles_per_hit=8,group=lines[i:i+6]))
(w/'next-source-snapshot-census.json').write_text(json.dumps(dict(status='census only, new complete RAM-value source publication and liveness proof required',readonly_snapshots=rows,immediate_transfer_candidates=literal),indent=2)+'\n')
print(len(rows),'readonly snapshot candidates;',len(literal),'immediate transfer candidates')
for r in rows:print(r['profile'],r['workload'],r['line'],r['original_formal'],'->',r['actual'])
