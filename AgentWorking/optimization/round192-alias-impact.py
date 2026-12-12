"""Actual store opcode/data accounting and independent page/stack tracing."""
import collections,ctypes as c,json,os,re,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from optimization_report import digest
from verify_pointer_reuse import Image
from call_calibration_protocol import cases as original_cases
from parameter_alias_protocol import cases as xor_cases
sys.path.insert(0,'build/opt-after/round192/native');from readonly_alias import bind
from assignments import symbols
w=Path('build/opt-after/round192');out=w/'impact';out.mkdir(exist_ok=True);rows=[];traces=[];files=[Path(__file__)];builds=[[],[]];metrics=[dict(rows=[]),dict(rows=[])]
groups=[('primary',[Path('build/opt-after/round191/calls/zeropage-builds.json'),w/'calls/zeropage-builds.json'],[Path('build/opt-after/round191/calls/zeropage-measurements.json'),w/'calls/zeropage-measurements.json']),('default',[w/'controls-before-builds.json',w/'controls-after-builds.json'],[Path('build/opt-after/round191/controls-measurements.json'),w/'controls-measurements.json']),('parameter',[w/'xor-before/xor-builds.json',w/'xor-after/xor-builds.json'],[w/'xor-before/xor-measurements.json',w/'xor-after/xor-measurements.json']),('masked',[w/'masked-before/masked-builds.json',w/'masked-after/masked-builds.json'],[w/'masked-before/masked-measurements.json',w/'masked-after/masked-measurements.json'])]
for profile,manifests,measurements in groups:
 for phase in(0,1):
  values=json.loads(manifests[phase].read_text());builds[phase].extend(dict(r,proof_name=(profile+'-'+r['compiler']+'-'+r['workload'])if profile not in('parameter','masked')else r['compiler'])for r in values);metrics[phase]['rows'].extend(json.loads(measurements[phase].read_text())['rows'])
 files+=manifests+measurements

library=Path('build/opt-after/round13/peddle-profile.dylib');lib=c.CDLL(str(library.resolve()));files.append(library)
branch={0x10:(0x80,False),0x30:(0x80,True),0x50:(0x40,False),0x70:(0x40,True),0x90:(1,False),0xb0:(1,True),0xd0:(2,False),0xf0:(2,True)};indexed={0x19,0x1d,0x39,0x3d,0x59,0x5d,0x79,0x7d,0xb9,0xbd,0xbc,0xbe,0xd9,0xdd,0xf9,0xfd};indirect={0x11,0x31,0x51,0x71,0xb1,0xd1,0xf1}
for a,b,ma,mb in zip(*builds,*[m['rows']for m in metrics],strict=True):
 name=a['proof_name'];images=[Path(r['artifact'])for r in(a,b)];texts=[Path(str(p)+'.asm').read_text()for p in images];labs=[symbols(p)for p in images];maps=[json.loads(Path(str(p)+'.zpmap.json').read_text())for p in images];path=w/'native'/(name+'-parameters.json');catalog=json.loads(path.read_text())if path.exists()else None;cert=bind(texts,labs,maps,catalog);new=[r for r in cert['aliases']if not r['existing']]
 points={point[0]: (r,point[2])for r in new for point in r['stores']};lines=[]
 for i,line in enumerate(texts[0].splitlines()):
  if i in points:lines.append(f'zeropage_r189_copy_{i}:')
  lines.append(line)
 asm=out/(name+'.asm');asm.write_text('\n'.join(lines)+'\n');prg=asm.with_suffix('.prg');tass=os.environ.get('ZEROPAGE_64TASS')or str(Path('../zeropage-tooling/bin/64tass').resolve());q=subprocess.run([tass,'--m65xx','--cbm-prg','--vice-labels','-l',str(prg)+'.labels','-o',str(prg),str(asm)],capture_output=True,text=True);log=asm.with_suffix('.log');log.write_text(q.stdout+q.stderr);q.check_returncode();assert prg.read_bytes()==images[0].read_bytes();labels=symbols(prg);data=prg.read_bytes();origin=data[0]|data[1]<<8;stores=[]
 for index,(alias,byte)in points.items():
  pc=labels[f'zeropage_r189_copy_{index}'];offset=pc-origin+2;op=data[offset];address=data[offset+1]|data[offset+2]<<8;assert op==(0x8d,0x8e)[byte]and address==alias['old_address']+byte;stores.append(dict(pc=pc,opcode=op,operand=address,width=3,cycles=4))
 assert len(stores)==2*len(new)and images[0].stat().st_size-images[1].stat().st_size==sum(s['width']for s in stores)+2*len(new)
 rows.append(dict(profile=name,stores=stores,code_bytes_removed=6*len(new),data_bytes_reclaimed=2*len(new),nominal_cycles_per_iteration=8*len(new)));files.extend([asm,prg,Path(str(prg)+'.labels'),log,*[Path(str(p)+s)for p in images for s in('','.asm','.labels','.zpmap.json')]])
 cases=xor_cases if a['workload']=='xor'else original_cases
 for count in(0,1,255):
  chosen=next(v for v in cases(a['workload'])if v.count==count and int.from_bytes(v.inputs[:2],'little')==65535);phases=[]
  for build,metric in zip((a,b),(ma,mb),strict=True):
   im=Image(lib,Path(build['artifact']));m=im.machine
   try:
    im.reset(m);im.set_sp(m,0xf9);im.set_p(m,0x20);im.set_pc(m,im.labels['benchmark']);im.write(m,0x1fa,255);im.write(m,0x1fb,0xcd);im.write(m,1,0x37)
    for address,value in((0xf7,0),(0xf8,0xc8),(0xf9,0),(0xfa,0xc8)):im.write(m,address,value)
    for offset,value in enumerate(chosen.inputs):im.write(m,0xc100+offset,value)
    totals=collections.Counter();ops=collections.Counter();high_snapshots=[]
    for _ in range(200000):
     r=im.regs(m);pc=r.pc
     if pc==0xce00:break
     if build is a:
      for index,(alias,byte)in points.items():
       if byte==1 and pc==labels[f'zeropage_r189_copy_{index}']:high_snapshots.append(dict(formal=alias['label'],caller_high=im.read(m,labs[0][alias['actual']]+1),formal_high=r.x,read_mask=alias['read_mask']))
     op=im.read(m,pc);assert op!=0;ops[op]+=1;im.step(m);after=im.regs(m);cycles=after.cycles-r.cycles
     if op in branch:
      mask,want=branch[op];taken=bool(r.p&mask)==want;disp=im.read(m,pc+1);disp=disp-256 if disp>=128 else disp;target=(pc+2+disp)&65535;assert after.pc==(target if taken else(pc+2)&65535);extra=cycles-2-int(taken);assert extra in(0,1);totals['branch_base']+=2+int(taken);totals['branch_page']+=extra
     elif op in indexed:
      extra=cycles-4;assert extra in(0,1);totals['indexed_base']+=4;totals['indexed_page']+=extra
     elif op in indirect:
      extra=cycles-5;assert extra in(0,1);totals['indexed_base']+=5;totals['indexed_page']+=extra
     else:totals['other']+=cycles
    else:raise AssertionError('step budget')
    assert im.regs(m).sp==0xfb and sum(totals.values())==im.regs(m).cycles
    assert im.read(m,0xc110)|(im.read(m,0xc111)<<8)==int.from_bytes(chosen.outputs,'little')
    expected=next(r for r in metric['cases_detail']if r['name']==chosen.name);assert expected['cycles']==im.regs(m).cycles
    phases.append(dict(cycles=im.regs(m).cycles,categories=dict(totals),opcodes=dict(ops),old_full_high_snapshots=high_snapshots))
   finally:im.close()
  delta={key:phases[1]['categories'].get(key,0)-phases[0]['categories'].get(key,0)for key in set(phases[0]['categories'])|set(phases[1]['categories'])};assert delta.get('other',0)==-8*count*len(new)and all(v==0 for k,v in delta.items()if k!='other')
  opcode_delta={key:phases[1]['opcodes'].get(key,0)-phases[0]['opcodes'].get(key,0)for key in set(phases[0]['opcodes'])|set(phases[1]['opcodes'])};assert all(value==(-count*len(new)if key in(0x8d,0x8e)else 0)for key,value in opcode_delta.items())
  if name=='zeropage-masked-static':assert len(phases[0]['old_full_high_snapshots'])==count and all(v['caller_high']==255 and v['formal_high']==0 for v in phases[0]['old_full_high_snapshots'])
  traces.append(dict(profile=name,count=count,seed=65535,case=chosen.name,observed=phases,cycle_deltas=delta,opcode_deltas=opcode_delta));print(name,count,delta,flush=True)

(out/'proof.json').write_text(json.dumps(dict(status='green',paired_traces=len(traces),rows=rows,traces=traces,method='Test-only labels assemble byte-identically and identify the actual deleted absolute STA/STX and their formal addresses:6 code bytes/8 cycles plus2 exact data bytes each. Independent Peddle instruction stepping reproduces all18 source profiles at zero/one/255 counts andFFFF seed, separates branch/index page effects and asserts every retained opcode count including PHA/PLA is equal. Masked FFFF traces explicitly retain caller high255 versus complete formal high0, including the real store of that high byte. All sampled case metric differences are separately checked at record time.',sha256={str(p):digest(p)for p in files}),indent=2)+'\n')
