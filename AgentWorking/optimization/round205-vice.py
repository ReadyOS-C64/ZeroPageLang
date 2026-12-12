"""Batch changed byte/word sources and their actual stack counterparts in VICE."""
import json,os,re,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from optimization_report import digest
w=Path('build/opt-after/round205');out=w/'vice';out.mkdir(exist_ok=True);rows=[];files=[Path(__file__)];saved=json.loads((w/'production/profile-builds.json').read_text())if(w/'production/profile-builds.json').exists()else json.loads((w/'commute-probe/profile-builds.json').read_text())
for family,workload in [('expression','leaf'),('byte','byte_nested')]:
 for convention in('static','stack'):
  key='zeropage-'+family+'-'+convention;original=Path(next(r['source']for r in saved if r['compiler']==key and r['workload']==workload));text=original.read_text();match=re.search(r'export fn main\(\) void\s*\{\s*benchmark\(\);\s*\}',text);assert match;calls=[]
  for seed,count in[(0,0),(0xffff,1),(0x80ff,7),(0x1234,31),(0xffff,255)]:
   if family=='expression':expected=(seed+count*0x8103+count*(count-1)//2)&65535
   else:
    expected=seed&255
    for i in range(count):x=((seed>>8)+9*i)&255;expected=(expected+x+(40 if x<128 else 54))&255
   calls.append(f'    seed.* = {seed}; count.* = {count}; benchmark(); if (output.* != {expected}) {{ okay = false; }}')
  main='export fn main() void {\n    const seed: *volatile u16 = @ptrFromInt(0xc100);\n    const count: *volatile u8 = @ptrFromInt(0xc102);\n    const output: *volatile u16 = @ptrFromInt(0xc110);\n    const status: *volatile u8 = @ptrFromInt(0xc120);\n    status.* = 0; var okay: bool = true;\n'+'\n'.join(calls)+'\n    if (okay) { status.* = 5; } else { status.* = 2; }\n}'
  name=family+'-'+convention;source=out/(name+'.zp64');source.write_text(text[:match.start()]+main+text[match.end():]);images=[]
  for phase in('before','after'):
   image=out/(name+'-'+phase+'.prg');q=subprocess.run([str(w/('zp64c-'+phase)),'compile',str(source),'-o',str(image)],capture_output=True,text=True);log=image.with_suffix('.compile.log');log.write_text(q.stdout+q.stderr);q.check_returncode();images.append(image);files.append(log)
  if convention=='static':assert images[0].stat().st_size-images[1].stat().st_size==(6 if family=='expression'else 3)
  else:assert images[0].read_bytes()==images[1].read_bytes()
  plan=out/(name+'.vice.yaml');template=Path('build/opt-after/round143/vice/known-base.vice.yaml').read_text();plan.write_text(re.sub(r'(?m)^    autostart_prg: .+$','    autostart_prg: '+json.dumps(str(images[1].resolve())),template).replace('zeropage_stack_known_base','zeropage_commute_r205_'+name).replace('assert_border','assert_result').replace('start: 53280','start: 49440').replace('end: 53280','end: 49440').replace('equals_hex: "f5"','equals_hex: "05"'))
  env=dict(os.environ,DEVELOPER_DIR='/Library/Developer/CommandLineTools',PATH='/opt/homebrew/Cellar/vice/3.10/bin:'+os.environ['PATH']);q=subprocess.run(['dotnet','build/vice-harness/ViceTasks.Binary/bin/Debug/net8.0/ViceTasks.Binary.dll','run-plan','--plan',str(plan.resolve()),'--no-tui','--close-vice'],capture_output=True,text=True,env=env);log=out/(name+'-run.log');log.write_text(q.stdout+q.stderr);q.check_returncode();response=json.loads(q.stdout);manifest=Path(response['Manifest']);m=json.loads(manifest.read_text(encoding='utf-8-sig'));assert response['Status']==m['status']=='success'and not m['degraded_steps']and all(s['status']=='ok'for s in m['steps']);rows.append(dict(family=family,convention=convention,source_cases=5,steps=len(m['steps']),prg_bytes=[p.stat().st_size for p in images],manifest=str(manifest)));files.extend([source,original,plan,log,manifest,*[Path(str(p)+ext)for p in images for ext in('','.asm','.labels','.zpmap.json')]]);print(name,'five independent oracle cases green',flush=True)
(out/'proof.json').write_text(json.dumps(dict(status='green',rows=rows,source_cases=20,steps=sum(r['steps']for r in rows),method='Original first-class expression and byte nested benchmark functions and their actual stack counterparts; only generated main changes to check five independent integer inputs per source in one VICE run. Changed static word/byte images shrink6/3B; both stack counterparts exact. Normal interrupts enabled. This is an integration/correctness gate; timings remain native benchmark measurements.',sha256={str(p):digest(p)for p in files}),indent=2)+'\n')
