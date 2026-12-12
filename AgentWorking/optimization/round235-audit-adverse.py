import json,os,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from run_call_calibration import sha
from call_calibration_measure import labels
w=Path('build/opt-after/round235');out=w/'adverse';out.mkdir(exist_ok=True);original=Path('examples/benchmarks/calls/leaf_stack.zp64').read_text()
def watch(at):return original.replace('export fn main() void { benchmark(); }',f'export fn main() void {{ benchmark(); const p:*volatile u8=@ptrFromInt({at});_=p.*; }}')
variants={'public':original+'\nexport fn external_entry(value:u8)u8{return value;}\n','zero_page':watch('0x00f7'),'hardware_stack':watch('0x0100'),'arena':watch('0xc800'),'code':watch('0x081c'),'conflicting_context':original.replace('export fn main() void { benchmark(); }','fn other()callconv(.stack)u16{return workload_step(1,2);}\nexport fn main()void{benchmark();_=other();}'),'retained_capacity_guard':original.replace('at 0xc800 size 256','at 0xc800 size 4')}
rows=[]
for name,text in variants.items():
 source=out/(name+'.zp64');source.write_text(text);images=[]
 for phase in('before','after'):
  artifact=out/(name+'-'+phase+'.prg');q=subprocess.run([str(w/('zp64c-'+phase)),'compile',str(source),'-o',str(artifact)],capture_output=True,text=True,env=dict(os.environ,ZEROPAGE_64TASS=str(Path('../zeropage-tooling/bin/64tass').resolve())));(out/(name+'-'+phase+'.log')).write_text(q.stdout+q.stderr);q.check_returncode();images.append(artifact)
 assert images[0].read_bytes()==images[1].read_bytes(),name
 assert '; loop stack reservation 'not in Path(str(images[1])+'.asm').read_text(),name
 if name=='retained_capacity_guard':assert 'zeropage_stack_guard_'in Path(str(images[1])+'.asm').read_text()
 rows.append(dict(name=name,source=str(source),exact_fallback=True));print(name,'exact normal source fallback green',flush=True)
before=w/'before/profiles/zeropage-stack/leaf/workload.prg';after=w/'after/profiles/zeropage-stack/leaf/workload.prg';plan=w/'native-proof/zeropage-stack-leaf.plan';cases=w/'native-proof/zeropage-stack-leaf.cases';lab=labels(Path(str(after)+'.labels'));raw=after.read_bytes();origin=int.from_bytes(raw[:2],'little');faults=[]
for name,pc,expected in [('wrong_reservation',lab['while_0_top']-3,7),('wrong_restoration',lab['while_0_done']+1,0),('wrong_full_word_high',lab['workload_step']+2,0xc8)]:
 bad=bytearray(raw);at=pc-origin+2;assert bad[at]==expected,(name,bad[at]);bad[at]^=1;image=out/(name+'.prg');image.write_bytes(bad);q=subprocess.run([str(w/'native'),str(before),str(image),str(plan),str(cases)],capture_output=True,text=True);(out/(name+'.log')).write_text(q.stdout+q.stderr);assert q.returncode==5 and 'case='in q.stderr,(name,q.returncode,q.stderr);faults.append(dict(name=name,exit_code=q.returncode));print(name,'actual native fault rejected',flush=True)
files=[Path(__file__),w/'native',plan,cases,*[p for p in out.rglob('*')if p.is_file()and p.name!='proof.json']]
(out/'proof.json').write_text(json.dumps(dict(status='green',source_controls=rows,native_faults=faults,method='Seven full normal CLI source controls preserve exact saved PRGs and no new reservation, including actual retained too-small-capacity guards. Existing full-host nine runtime traps remain green. Three real native byte faults (reservation, restoration, full-word high-byte load) fail original complete main/call/raw ABI/oracle checks. Unit tests additionally cover eight altered native control/alias/reader/flag/note packets and strict width-note schema.',sha256={str(p):sha(p)for p in files}),indent=2)+'\n')
