"""Focused real C64 execution of original static/stack nested workloads."""
import json,os,re,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from optimization_report import digest
w=Path('build/opt-after/round202');v=w/'vice';v.mkdir(exist_ok=True);files=[Path(__file__)];rows=[]
# Independent Python integer recurrence, with wrapping only at the declared word.
def oracle(seed,count):
 state=seed
 for i in range(count):state=(2*state+9*i+0x305)&65535
 return state
for convention in('static','stack'):
 original=Path('examples/benchmarks/calls/nested_'+convention+'.zp64');text=original.read_text();assert 'export fn main() void { benchmark(); }'in text
 calls=[]
 for seed,count in[(0,0),(0xffff,1),(0x80ff,7),(0x1234,31),(0xffff,255)]:calls.append(f'    seed.* = {seed}; count.* = {count}; benchmark(); if (output.* != {oracle(seed,count)}) {{ okay = false; }}')
 text=text.replace('export fn main() void { benchmark(); }','export fn main() void {\n    const seed: *volatile u16 = @ptrFromInt(0xc100);\n    const count: *volatile u8 = @ptrFromInt(0xc102);\n    const output: *volatile u16 = @ptrFromInt(0xc110);\n    const status: *volatile u8 = @ptrFromInt(0xc120);\n    status.* = 0; var okay: bool = true;\n'+'\n'.join(calls)+'\n    if (okay) { status.* = 5; } else { status.* = 2; }\n}')
 source=v/(convention+'.zp64');source.write_text(text);images=[];logs=[]
 for phase in('before','after'):
  image=v/(convention+'-'+phase+'.prg');compiler=w/('zp64c-'+phase);q=subprocess.run([str(compiler),'compile',str(source),'-o',str(image)],capture_output=True,text=True);log=image.with_suffix('.compile.log');log.write_text(q.stdout+q.stderr);q.check_returncode();images.append(image);logs.append(log)
 if convention=='static':assert images[1].stat().st_size==images[0].stat().st_size-16
 else:assert images[0].read_bytes()==images[1].read_bytes()
 plan=v/(convention+'.vice.yaml');template=Path('build/opt-after/round143/vice/known-base.vice.yaml').read_text();plan.write_text(re.sub(r'(?m)^    autostart_prg: .+$','    autostart_prg: '+json.dumps(str(images[1].resolve())),template).replace('zeropage_stack_known_base','zeropage_late_inline_r202_'+convention).replace('assert_border','assert_result').replace('start: 53280','start: 49440').replace('end: 53280','end: 49440').replace('equals_hex: "f5"','equals_hex: "05"'))
 env=dict(os.environ,DEVELOPER_DIR='/Library/Developer/CommandLineTools',PATH='/opt/homebrew/Cellar/vice/3.10/bin:'+os.environ['PATH']);harness='build/vice-harness/ViceTasks.Binary/bin/Debug/net8.0/ViceTasks.Binary.dll';q=subprocess.run(['dotnet',harness,'run-plan','--plan',str(plan.resolve()),'--no-tui','--close-vice'],capture_output=True,text=True,env=env);log=v/(convention+'-run.log');log.write_text(q.stdout+q.stderr);q.check_returncode();response=json.loads(q.stdout);manifest=Path(response['Manifest']);m=json.loads(manifest.read_text(encoding='utf-8-sig'));assert response['Status']==m['status']=='success'and not m['degraded_steps']and all(s['status']=='ok'for s in m['steps']);rows.append(dict(convention=convention,assertions=5,steps=len(m['steps']),prg_bytes=[p.stat().st_size for p in images],manifest=str(manifest)));files.extend([source,original,plan,log,manifest,*logs,*[Path(str(p)+ext)for p in images for ext in('','.asm','.labels','.zpmap.json')]]);print(convention,'five complete nested source oracle cases green',flush=True)
(v/'proof.json').write_text(json.dumps(dict(status='green',rows=rows,steps=sum(r['steps']for r in rows),source_cases=10,method='Original nested static and stack first-class examples retain their workload functions and source-owned memory/callconv declarations; generated main runs five independent wrapping integer oracle cases on real VICE including count0/255. Static image shrinks16B; stack image is exact before/after. Normal C64 interrupts remain enabled.',sha256={str(p):digest(p)for p in files}),indent=2)+'\n')
