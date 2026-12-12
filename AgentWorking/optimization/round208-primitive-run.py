"""Fresh all-word/C-D-I-V packet equivalence and source publication controls."""
import json,re,subprocess,sys
from pathlib import Path
sys.path.insert(0,'build/opt-after/round201/proof');from bind import assemble
sys.path.insert(0,'scripts');from optimization_report import digest
w=Path('build/opt-after/round208/primitive');rows=[];files=[Path(__file__),w/'generator.zig',w/'generator.log',w/'compare.cpp',w/'compare',w/'build.log',Path('src/codegen/tass64/inline_word_transfers.zig'),Path('build/opt-after/round208/proof/compare.cpp')]
for oi,op in enumerate(('adc','sbc')):
 for ki,k in enumerate((0,1,129,255)):
  texts=[(w/f'packet-{oi}-{ki}-{ph}.asm').read_text()for ph in(0,1)];asm=[assemble(f'kernel-{oi}-{ki}-{ph}',text,folder=w)for ph,text in enumerate(texts)];plan=w/f'packet-{oi}-{ki}.txt';data=[str(a['labels']['run'])for a in asm]
  for a in asm:
   for i,line in enumerate(a['lines']):
    if m:=re.fullmatch(r'\s*; zeropage_private_parameter_store caller=run owner=f binding=x label=f_x byte=([01]) register=([axy])',line):data.extend(map(str,(a['pc'](i),'axy'.index(m[2]))))
  assert len(data)==10;plan.write_text(' '.join(data)+'\n');images=[a['files'][1]for a in asm];q=subprocess.run([str(w/'compare'),*map(str,images),str(plan)],capture_output=True,text=True);log=w/f'packet-{oi}-{ki}.log';log.write_text(q.stdout+q.stderr);q.check_returncode();observed=json.loads(q.stdout);assert observed['pairs']==1114112;negative=subprocess.run([str(w/'compare'),*map(str,images),str(plan),'wrong-source'],capture_output=True,text=True);nl=w/f'packet-{oi}-{ki}-negative.log';nl.write_text(negative.stdout+negative.stderr);assert negative.returncode!=0 and'rawCPU=1'in negative.stderr;rows.append(dict(op=op,high_constant=k,observed=observed));files.extend([plan,log,nl,*[w/f'packet-{oi}-{ki}-{ph}.asm'for ph in(0,1)]])
  for a in asm:files+=a['files']
  print(op,k,observed,flush=True)
(w/'proof.json').write_text(json.dumps(dict(status='green',fresh_backend_pairs=sum(r['observed']['pairs']for r in rows),negative_cases=8,rows=rows,method='Eight freshly generated current pass kernels for ADC/SBC high constants0/1/129/255. Every word high/low pair times16 C/D/I/V combinations incl invalid BCD, plus every high/status with invertible low permutation. X derived, four rotating SPs; not a complete all-register/status/SP Cartesian grid. Real old A/X and new Y/A publications each independently match full incoming word. Exact raw return CPU/SP, ordered actual source/hardware events and six-cycle gain agree. Eight equal-CPU wrong-source controls reject. Manual backend packets test arbitrary payload/flags rather than frontend integer semantics; whole source is separate.',sha256={str(p):digest(p)for p in files}),indent=2)+'\n')
