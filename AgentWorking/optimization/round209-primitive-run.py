"""Fresh actual RAM-word/flag payload proof for current generated load-elision packets."""
import json,re,subprocess,sys
from pathlib import Path
sys.path.insert(0,'build/opt-after/round201/proof');from bind import assemble
sys.path.insert(0,'scripts');from optimization_report import digest
w=Path('build/opt-after/round209/primitive');rows=[];files=[Path(__file__),w/'generator.zig',w/'generator.log',w/'compare.cpp',w/'compare',w/'build.log',Path('src/codegen/tass64/readonly_argument_loads.zig'),Path('build/opt-after/round209/proof/compare.cpp')]
for ti,ty in enumerate(('u16','u8')):
 for ki,k in enumerate((0,255)):
  texts=[(w/f'packet-{ti}-{ki}-{ph}.asm').read_text()for ph in(0,1)];asm=[assemble(f'kernel-{ti}-{ki}-{ph}',text,folder=w)for ph,text in enumerate(texts)];markers=[];ram=[];reads=[];spans=[];start=next(i for i,l in enumerate(asm[0]['lines'])if l.strip()=='ldx run_state+1');end=start+6
  for a,b in zip(asm[0]['inventory']['sections'],asm[1]['inventory']['sections'],strict=True):
   if a['kind']=='code'or not a['size']:continue
   assert(a['kind'],a['owner'],a['size'],a['labels'])==(b['kind'],b['owner'],b['size'],b['labels']);spans.append([a['start'],b['start'],a['size']])
  for phase,a in enumerate(asm):
   pc=a['pc'];base=a['labels']['run_state'];markers.append([phase,pc(start),start,11,start,0,0]);markers.append([phase,pc(end),end,11,end,0,0])
   if phase:
    for byte in(1,0):markers.append([phase,pc(start),start,13,0,byte,base+byte])
   for i,line in enumerate(a['lines']):
    m=re.fullmatch(r'\s*; zeropage_private_parameter_store caller=run owner=f binding=x label=f_x byte=([01]) (register=([axy])|memory=run_state)',line)
    if not m:continue
    byte=int(m[1]);ram.append([phase,i,base+byte]);markers.append([phase,pc(i),i,15 if phase else 2,i,byte,base+byte if phase else'axy'.index(m[3])])
  for i,byte in((start,1),(start+1,0)):reads.append([asm[0]['pc'](i),asm[0]['labels']['run_state']+byte,byte])
  # Markers at the same PC must follow source line order; group entry/witnesses
  # precede both complete source publications, and group exit follows them.
  markers.sort(key=lambda r:(r[0],r[2],0 if r[3]==11 else 1 if r[3]==13 and r[5]==1 else 2 if r[3]==13 else 3))
  header=[asm[0]['labels']['run'],asm[1]['labels']['run'],asm[0]['labels']['run_state'],asm[1]['labels']['run_state'],asm[0]['labels']['run_i'],asm[1]['labels']['run_i'],len(spans),len(markers),len(reads),len(ram)];plan=w/f'packet-{ti}-{ki}.txt';plan.write_text(' '.join(map(str,header))+'\n'+''.join(' '.join(map(str,row))+'\n'for group in(spans,markers,reads,ram)for row in group));images=[a['files'][1]for a in asm];q=subprocess.run([str(w/'compare'),*map(str,images),str(plan)],capture_output=True,text=True);log=w/f'packet-{ti}-{ki}.log';log.write_text(q.stdout+q.stderr);q.check_returncode();observed=json.loads(q.stdout);assert observed['pairs']==1114112;files.extend([plan,log,*[w/f'packet-{ti}-{ki}-{ph}.asm'for ph in(0,1)]])
  for adverse in('wrong-source','wrong-ram-byte'):
   q=subprocess.run([str(w/'compare'),*map(str,images),str(plan),adverse],capture_output=True,text=True);nl=w/f'packet-{ti}-{ki}-{adverse}.log';nl.write_text(q.stdout+q.stderr);assert q.returncode!=0 and'rawCPU=1'in q.stderr;files.append(nl)
  rows.append(dict(next_type=ty,kill_x=k,observed=observed));print(ty,k,observed,flush=True)
  for a in asm:files+=a['files']
(w/'proof.json').write_text(json.dumps(dict(status='green',fresh_backend_pairs=sum(r['observed']['pairs']for r in rows),negative_cases=8,rows=rows,method='Four freshly generated current production API packets cover canonical next u8/u16 objects and killing X immediates0/255. Every source RAM word times16 C/D/I/V combinations, plus every high/status with invertible low permutation; incoming AX/Y and next byte derived, four rotating SPs. Complete old actual loaded A/X versus new actual mapped RAM publications and ordered old-effective-read/new-RAM identity witnesses agree, along with all remaining memory/HW events, exact raw entry/exit/return CPU/SP/data and8cycle gain. Eight equal-CPU adverse controls reject wrong source identity and wrong RAM-byte identity even with equal numeric bits. Manual backend payloads are separate from frontend/source integer semantics, not a full all-register/data/status/SP Cartesian grid.',sha256={str(p):digest(p)for p in files}),indent=2)+'\n')
