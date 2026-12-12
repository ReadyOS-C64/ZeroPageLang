"""Whole-source observer fallback and sensitivity to actual prefix corruption."""
import json,os,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from run_call_calibration import sha
w=Path('build/opt-after/round248');out=w/'adverse';out.mkdir(exist_ok=True);original=Path('examples/benchmarks/calls/real_calls/nested_static.zp64');raw=original.read_text();rows=[]
from call_calibration_measure import labels
control_labels=labels(Path('build/opt-after/round248/before/profiles/zeropage-real-call-static/nested/workload.prg.labels'))
variants=[('public','export fn observer() void {}\n'),('formal-observer',f'const watch:*volatile u8=@ptrFromInt({control_labels["workload_mix_word"]});_=watch.*;'),('scratch-observer',f'const watch:*volatile u8=@ptrFromInt({control_labels["zeropage_call_arg_0"]});_=watch.*;'),('HW-observer','const watch:*volatile u8=@ptrFromInt(0x01ff);_=watch.*;'),('code-observer','const watch:*volatile u8=@ptrFromInt(0x081c);_=watch.*;'),('opaque','asm {\n nop\n}\n'),('public-helper','')]
for name,addition in variants:
 src=out/(name+'.zp64');src.write_text(raw.replace('fn workload_mix(','export fn workload_mix(')if name=='public-helper'else raw.replace('export fn main() void {',addition+'export fn main() void {'if name=='public'else'export fn main() void {'+addition));images=[]
 for phase in('before','after'):
  image=out/(name+'-'+phase+'.prg');q=subprocess.run([str(w/('zp64c-'+phase)),'compile',str(src),'-o',str(image)],capture_output=True,text=True,env=dict(os.environ,ZEROPAGE_64TASS=str(Path('../zeropage-tooling/bin/64tass').resolve())));Path(str(image)+'.log').write_text(q.stdout+q.stderr);q.check_returncode();images.append(image)
 assert images[0].read_bytes()==images[1].read_bytes(),name;rows.append(dict(name=name,source=str(src),before=str(images[0]),after=str(images[1]),exact=True));print(name,'normal CLI fallback exact',flush=True)
r=next(r for r in json.load(open(w/'emission-proof.json'))['rows']if r['name']=='zeropage-real-call-static-nested');data=Path(r['after']).read_bytes();gate=data.index(bytes([0x08,0x68,0x29,8,0xd0]));restore=data.index(bytes([0xee]));assert restore>gate
# Identify actual source count INC, not an arbitrary opcode in data.
from call_calibration_measure import labels
lab=labels(Path(r['after']+'.labels'));count=lab[r['count']];restore=data.index(bytes([0xee,count&255,count>>8]));formal_address=lab['workload_mix_word']+1;formal=data.index(bytes([0x8d,formal_address&255,formal_address>>8]));faults=[]
for name,index,values in [('wrong-D-mask',gate+3,bytes([4])),('unbalanced-status-pull',gate+1,bytes([0xea])),('missing-count-restoration',restore,bytes([0xea]*3)),('wrong-full-formal-high',formal,bytes([0xea]*3))]:
 changed=bytearray(data);changed[index:index+len(values)]=values;bad=out/(name+'.prg');bad.write_bytes(changed)
 # Unique output path for each negative run; accepted evidence is immutable.
 allcases=(w/'native-proof/zeropage-real-call-static-nested.cases').read_text().splitlines()[1:];selected=allcases[:900]+[line for line in allcases[900:16260]if int(line.split()[0])&8][:240];casefile=out/(name+'.cases');casefile.write_text(str(len(selected))+'\n'+'\n'.join(selected)+'\n')
 q=subprocess.run([str(w/'native'),r['before'],str(bad),str(w/'native-proof/zeropage-real-call-static-nested.plan'),str(casefile)],capture_output=True,text=True);log=out/(name+'.log');log.write_text(q.stdout+q.stderr);assert q.returncode==5,(name,q.returncode,q.stderr);faults.append(dict(name=name,image=str(bad),byte_address=index-2+0x801,return_code=q.returncode));print(name,'native proof rejected',flush=True)
files=[Path(__file__),original,w/'native',w/'native.cpp',w/'emission-proof.json',*[p for p in out.rglob('*')if p.is_file()]]
(w/'adverse-proof.json').write_text(json.dumps(dict(status='green',source_controls=rows,native_faults=faults,method='Seven actual normal CLI public/formal/scratch/HW/code/opaque/public-helper observer inputs retain byte-identical saved/current fallback. Four independent final-image corruptions must fail raw CPU/full formal/pointer/count/real hardware stack verification. Accepted case detail files never used as negative-run output paths. Unit tests separately reject missing or conditionally staged formals, unknown helper reads/writes, unknown notes/Y, skipped calls, external entries and duplicate generated labels.',sha256={str(p):sha(p)for p in files}),indent=2)+'\n')
