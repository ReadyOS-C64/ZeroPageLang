"""Attribute current original benchmark cycles to real emitted instructions."""
import collections,ctypes,json,re,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts')
from verify_pointer_reuse import Image
from call_calibration_protocol import cases
from optimization_report import digest
w=Path('build/opt-after/round183');p=w/'hot';p.mkdir(exist_ok=True);libpath=Path('build/opt-after/round13/peddle-profile.dylib');lib=ctypes.CDLL(str(libpath.resolve()));manifest=w/'calls/zeropage-builds.json';measurements=w/'calls/zeropage-measurements.json';builds=json.loads(manifest.read_text());metrics=json.loads(measurements.read_text());files=[Path(__file__),libpath,manifest,measurements];rows=[]
for build,metric in zip(builds,metrics['rows'],strict=True):
 assert(build['compiler'],build['workload'])==(metric['compiler'],metric['workload'])
 image=Path(build['artifact']);assert digest(image)==build['files']['workload.prg']==metric['prg_sha256'];folder=p/(build['compiler']+'-'+build['workload']);folder.mkdir(exist_ok=True);raw=Path(str(image)+'.asm').read_text();annotated=[];mapping={}
 for line in raw.splitlines(keepends=True):
  if re.match(r'^\s*[a-z]{3}(?:\s|$)',line):
   label='zeropage_r179_hot_'+str(len(mapping));mapping[label]=line.strip();annotated.append(label+':\n')
  annotated.append(line)
 asm=folder/'annotated.asm';asm.write_text(''.join(annotated));binary=folder/'annotated.prg';lab=Path(str(binary)+'.labels');q=subprocess.run(['../zeropage-tooling/bin/64tass','--m65xx','--cbm-prg','--vice-labels','-l',str(lab),'-o',str(binary),str(asm)],capture_output=True,text=True);log=folder/'assemble.log';log.write_text(q.stdout+q.stderr);q.check_returncode();assert binary.read_bytes()==image.read_bytes()
 labels={m[2]:int(m[1],16)for line in lab.read_text().splitlines()if(m:=re.fullmatch(r'al ([0-9a-fA-F]+) \.(.+)',line))};instructions={labels[k]:v for k,v in mapping.items()if k in labels};sections=json.loads(Path(str(image)+'.zpmap.json').read_text())['sections'];code=[s for s in sections if s['kind']=='code' and s['size']]
 choices=list(cases(build['workload']));long=max(choices,key=lambda c:(c.count,int.from_bytes(c.inputs[:2],'little'),c.inputs));chosen=[long,choices[-1]]
 for case in chosen:
  im=Image(lib,image);m=im.machine;counts=collections.Counter();cycles=collections.Counter();functions=collections.Counter();opcodes=collections.Counter();calls=collections.Counter()
  try:
   im.reset(m);im.set_pc(m,im.labels['benchmark']);im.set_sp(m,0xf9);im.set_p(m,0x20);im.write(m,0x1fa,0xff);im.write(m,0x1fb,0xcd);im.write(m,1,0x37)
   for i,v in enumerate(case.inputs):im.write(m,0xc100+i,v)
   for address,value in((0xf7,0),(0xf8,0xc8),(0xf9,0),(0xfa,0xc8)):im.write(m,address,value)
   for _ in range(500000):
    r=im.regs(m)
    if r.pc==0xce00:break
    assert r.pc in instructions,(build['compiler'],build['workload'],hex(r.pc));owner=next(s['owner']for s in code if s['start']<=r.pc<s['end']);statement=instructions[r.pc]
    if statement.startswith('jsr '):calls[(owner,statement[4:])]+=1
    im.step(m);after=im.regs(m);delta=after.cycles-r.cycles;counts[r.pc]+=1;cycles[r.pc]+=delta;functions[owner]+=delta;opcodes[statement.split()[0]]+=delta
   else:raise AssertionError('timeout')
   assert bytes(im.read(m,0xc110+i)for i in range(2))==case.outputs
   expected=next(c for c in metric['cases_detail']if c['name']==case.name);assert r.cycles==expected['cycles']==sum(cycles.values())
   sites=[dict(pc=pc,statement=instructions[pc],owner=next(s['owner']for s in code if s['start']<=pc<s['end']),executions=counts[pc],cycles=value)for pc,value in cycles.most_common()]
   rows.append(dict(compiler=build['compiler'],workload=build['workload'],case=case.name,cycles=r.cycles,functions=dict(functions.most_common()),opcodes=dict(opcodes.most_common()),calls=[dict(caller=k[0],target=k[1],count=v)for k,v in calls.most_common()],sites=sites));print(build['compiler'],build['workload'],case.name,r.cycles,functions.most_common(2),opcodes.most_common(4),flush=True)
  finally:im.close()
 files.extend((image,Path(str(image)+'.asm'),Path(str(image)+'.labels'),Path(str(image)+'.zpmap.json'),asm,binary,lab,log))
(p/'proof.json').write_text(json.dumps(dict(status='green',profiled_cases=len(rows),rows=rows,method='Original six source benchmarks at one highest-count protocol case and their fixed canonical case. Actual Peddle instruction stepping, independent integer outputs and exact matching saved per-case cycles. Test-only per-instruction labels reassemble byte-identically. All measured cycles are attributed to actual PC/instruction/function/opcode and JSR target counts. Profiles guide next work; they do not claim an improvement or competitor ranking.',sha256={str(f):digest(f)for f in files}),indent=2)+'\n')
