"""Fresh all-word/C-D-I-V packet equivalence and source publication controls."""
import json,re,subprocess,sys
from pathlib import Path
sys.path.insert(0,'build/opt-after/round201/proof');from bind import assemble
sys.path.insert(0,'scripts');from optimization_report import digest
w=Path('build/opt-after/round210/primitive');rows=[];files=[Path(__file__),w/'generator.zig',w/'generator.log',w/'compare.cpp',w/'compare',w/'build.log',Path('build/opt-after/round210/word-prototype.zig'),Path('build/opt-after/round210/proof/compare.cpp')]
for shape in(0,1):
 for oi,op in enumerate(('adc','sbc')):
  for ki,k in enumerate((0,1,129,255)):
   texts=[(w/f'packet-{shape}-{oi}-{ki}-{ph}.asm').read_text()for ph in(0,1)];asm=[assemble(f'kernel-{shape}-{oi}-{ki}-{ph}',text,folder=w)for ph,text in enumerate(texts)];plan=w/f'packet-{shape}-{oi}-{ki}.txt';data=[str(a['labels']['run'])for a in asm]
   for a in asm:
    for i,line in enumerate(a['lines']):
     if m:=re.fullmatch(r'\s*; zeropage_private_parameter_store caller=run owner=f binding=x label=f_x byte=([01]) register=([axy])',line):data.extend(map(str,(a['pc'](i),'axy'.index(m[2]))))
   assert len(data)==10;data.append(str(8 if shape else 6));plan.write_text(' '.join(data)+'\n');images=[a['files'][1]for a in asm];q=subprocess.run([str(w/'compare'),*map(str,images),str(plan)],capture_output=True,text=True);log=w/f'packet-{shape}-{oi}-{ki}.log';log.write_text(q.stdout+q.stderr);q.check_returncode();observed=json.loads(q.stdout);assert observed['pairs']==1114112;negative=subprocess.run([str(w/'compare'),*map(str,images),str(plan),'wrong-source'],capture_output=True,text=True);nl=w/f'packet-{shape}-{oi}-{ki}-negative.log';nl.write_text(negative.stdout+negative.stderr);assert negative.returncode!=0 and'rawCPU=1'in negative.stderr;rows.append(dict(shape=shape,op=op,high_constant=k,observed=observed));files.extend([plan,log,nl,*[w/f'packet-{shape}-{oi}-{ki}-{ph}.asm'for ph in(0,1)]])
   for a in asm:files+=a['files']
   print(op,k,observed,flush=True)
(w/'proof.json').write_text(json.dumps(dict(status='green',fresh_backend_pairs=sum(r['observed']['pairs']for r in rows),negative_cases=16,rows=rows,method='Sixteen freshly generated kernels cover both old high-only and new extra-TAY packets, ADC/SBC high constants0/1/129/255. Every word high/low pair times16 C/D/I/V including invalid BCD plus every high/status with invertible low permutation. X derived/four rotating SPs, not all-register/status/SP Cartesian coverage. Complete old A/X versus new Y/A source bytes match incoming full word; exact raw return CPU/SP and source/HW journals agree. Old shape saves6cycles, new shape8. Sixteen equal-CPU wrong-source controls reject. These are arbitrary backend payload/flags, separate from frontend integer semantics.',sha256={str(p):digest(p)for p in files}),indent=2)+'\n')
