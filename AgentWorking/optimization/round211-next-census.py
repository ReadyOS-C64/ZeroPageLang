"""Lexical opportunity census, never an eligibility or semantic proof."""
import json,re,sys
from pathlib import Path
sys.path.insert(0,'scripts');from optimization_report import digest,input_digest
w=Path('build/opt-after/round211');rows=[];record=json.loads(Path('AgentWorking/optimization/round211-carry-scalar-selection.json').read_text());metrics={(r['compiler'],r['workload']):r for m in record['matrices']for r in m['rows']}
for r in json.loads((w/'production/profile-builds.json').read_text()):
 lines=Path(r['artifact']+'.asm').read_text().splitlines();loops=[]
 for i,line in enumerate(lines):
  if not re.fullmatch(r'while_\d+_body:',line.strip()):continue
  prefix=line.strip().removesuffix('_body:');end=next(j for j in range(i+1,len(lines))if lines[j].strip()==prefix+'_done:');body=lines[i+1:end];instructions=[s.strip()for s in body if re.fullmatch(r'\s*[a-z]{3}(?:\s+.*)?',s)];loops.append(dict(body_line=i,end_line=end,static_instruction_count=len(instructions),real_calls=[s for s in instructions if s.startswith('jsr ')],load_store_instructions=sum(s.split()[0]in('lda','ldx','ldy','sta','stx','sty')for s in instructions),source_publications=sum('zeropage_private_'in s for s in body),instructions=instructions))
 m=metrics[r['compiler'],r['workload']];rows.append(dict(profile=r['compiler'],workload=r['workload'],source=r['source'],source_sha256=digest(r['source']),input_sha256=input_digest(r['source']),artifact=r['artifact'],prg_sha256=digest(r['artifact']),prg_bytes=m['prg_bytes'][1],protocol_cycles=m['cycles'][1],working_ram=m['working_ram'][1],loops=loops))
(w/'next-opportunity-census.json').write_text(json.dumps(dict(status='lexical census only, not an optimizer proof',rows=rows,next='Measure pure bounded-loop/recurrence/register-promotion candidates and stack-call/frame traffic. Private source values require an observability proof for structural changes; no invented publications or relaxed public/IO/HW events.'),indent=2)+'\n');print(len(rows),'profiles censused;',sum(len(r['loops'])for r in rows),'loop bodies')
