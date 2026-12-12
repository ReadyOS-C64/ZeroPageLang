import json,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from run_call_calibration import sha
from call_calibration_measure import labels
w=Path('build/opt-after/round266');row=json.load(open(w/'binding-proof.json'))['rows'][0];raw=Path(row['after']).read_bytes();lab=labels(Path(row['after']+'.labels'));out=w/'adverse';out.mkdir(exist_ok=True);rows=[];first=row['packets'][0]
# All faults modify actual native bytes. None is a performance result.
faults=[('wrong-hoisted-read',first[2]+1,(first[4]+1).to_bytes(2,'little')),('wrong-hoisted-write',first[3]+1,(first[5]+1).to_bytes(2,'little')),('lost-accumulator-kill',row['packets'][-1][3]+3,b'\xa2')]
for name,pc,changed in faults:
 mutant=bytearray(raw);offset=pc-0x801+2;mutant[offset:offset+len(changed)]=changed;path=out/(name+'.prg');path.write_bytes(mutant);p=subprocess.run([str(w/'native'),row['before'],str(path),row['plan'],'renderer'],capture_output=True,text=True);log=out/(name+'.log');log.write_text(p.stdout+p.stderr);assert p.returncode==5 and not p.stdout,(name,p.returncode,p.stderr);rows.append(dict(name=name,image=str(path),sha256=sha(path),modified_native_pc=pc,exit_code=p.returncode,diagnostic=p.stderr.strip(),fault_kind='actual opcode/operand bytes'));print(name,'rejected',flush=True)
(out/'proof.json').write_text(json.dumps(dict(status='green',rows=rows,method='Actual normal after-image data-source/data-target/accumulator-kill faults; expected rejection5. Mutant images never count toward timing or improvement totals.'),indent=2)+'\n')
