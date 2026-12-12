import json,re,subprocess,shutil,sys
from pathlib import Path
sys.path.insert(0,'scripts')
from call_calibration_measure import labels,make_machine,run_workload
from byte_call_protocol import cases as byte_cases,required_input_offsets as byte_inputs
from run_call_calibration import sha
from parameter_alias_protocol import cases as xor_cases,required_input_offsets as xor_inputs
w=Path('build/opt-after/round264');rows=json.load(open(w/'literal-guard-census.json'));out=[]
def integer(s):return int(s[1:],16)if s.startswith('$')else int(s)
pat=re.compile(r'    lda #([^\n]+)\n    clc\n    adc #([^\n]+)\n    tax\n    lda #([^\n]+)\n    adc #([^\n]+)\n    cmp #([^\n]+)\n    bcc (zeropage_stack_guard_\d+_ok)\n    bne (zeropage_stack_guard_\d+_overflow)\n    cpx #([^\n]+)\n    beq \6\n(?:    bcc \6\n)?')
for row in rows:
 path=Path(row['artifact']);old=path.read_bytes();text=Path(str(path)+'.asm').read_text();m=pat.search(text);assert m
 low,addlow,high,addhigh,limhigh=map(integer,m.group(1,2,3,4,5));result=(high<<8)+low+(addhigh<<8)+addlow;assert result<=((limhigh<<8)|integer(m[8]));assert not((~(high^addhigh)&(high^(result>>8))&128))
 prefix=f'    lda #{result>>8}\n    ldx #{result&255}\n    clv\n    '+(f'cmp #{limhigh}'if result>>8<limhigh else f'cpx #{integer(m[8])}')+f'\n    jmp {m[6]}\n    .fill {12 if m[8]not in ("$00","0")else 10},0\n'
 text=text[:m.start()]+prefix+text[m.end():];dest=w/(row['name']+'-prototype.prg');asm=Path(str(dest)+'.asm');asm.write_text(text)
 q=subprocess.run(['../zeropage-tooling/bin/64tass','--m65xx','--cbm-prg','--vice-labels','--labels='+str(dest)+'.labels','-o',str(dest),str(asm)],capture_output=True,text=True);Path(str(dest)+'.assemble.log').write_text(q.stdout+q.stderr);q.check_returncode();assert len(old)==dest.stat().st_size
 a,b=labels(Path(str(path)+'.labels')),labels(Path(str(dest)+'.labels'));assert a==b
 shutil.copy2(str(path)+'.zpmap.json',str(dest)+'.zpmap.json');out.append(dict(row,before=str(path),after=str(dest)))
(w/'prototype-images.json').write_text(json.dumps(out,indent=2)+'\n')
lib,machine=make_machine(Path('build/analysis-r244/core-runner/calibration-peddle.dylib').resolve());original=json.load(open('build/opt-after/round263/benchmark-controls.json'))['rows'];metrics=[]
try:
 for row in out:
  if row['name']=='divide-stack':continue
  base=next(r for r in original if r['name']==row['name']);m=base['measurement'];results=[]
  for phase in ('before','after'):
   image=Path(row[phase]).resolve();request=dict(compiler=m['compiler'],workload=m['workload'],artifact=str(image),files={'workload.prg':sha(image)},software_stack=m['footprint']['software_stack'])
   kw=dict(case_source=byte_cases,required_inputs=byte_inputs)if m['workload'].startswith('byte_')else dict(case_source=xor_cases,required_inputs=xor_inputs)
   results.append(run_workload(lib,machine,request,**kw))
  assert results[0]['metrics']==m['metrics'];metrics.append(dict(name=row['name'],rows=results));print(row['name'],[r['metrics']['cycles']for r in results],flush=True)
finally:lib.calibration_destroy(machine)
(w/'prototype-metrics.json').write_text(json.dumps(metrics,indent=2)+'\n')
