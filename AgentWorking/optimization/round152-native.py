import ctypes,json,sys
from pathlib import Path
if not __debug__:raise SystemExit('Verification requires assertions')
sys.path.insert(0,'scripts')
from verify_pointer_reuse import Image
from verify_runtime_loop_pages import bind
from call_calibration_protocol import oracle,SEEDS
from optimization_report import digest
root=Path.cwd();w=root/'build/opt-after/round152';libpath=root/'build/opt-after/round13/peddle-profile.dylib';lib=ctypes.CDLL(str(libpath));load=bind(lib,'load',[ctypes.c_void_p,ctypes.c_uint16,ctypes.POINTER(ctypes.c_uint8),ctypes.c_size_t]);fill=(ctypes.c_uint8*256)(*([0xa5]*256));files=[Path(__file__),libpath];rows=[]
builds=[json.loads((p/'zeropage-builds.json').read_text())for p in(root/'build/opt-after/round151/calls-portable',w/'calls')]
for workload in('leaf','nested'):
 manifests=[next(r for r in b if r['compiler']=='zeropage-static'and r['workload']==workload)for b in builds];images=[Image(lib,Path(r['artifact']))for r in manifests];cases=0;cycles=[0,0];counts={}
 for r in manifests:
  files.extend(Path(r['artifact']+suffix)for suffix in('','.asm','.labels','.zpmap.json'));files.append(Path(r['source']))
 try:
  vectors=((seed,1)for seed in range(65536));edges=((seed,count)for seed in SEEDS for count in range(256))
  import itertools
  for seed,count in itertools.chain(vectors,edges):
   answers=[];expected=oracle(workload,seed,count);sp=(0x7f,0xc7,0xf1,0xf9)[cases&3]
   for j,i in enumerate(images):
    m=i.machine;i.reset(m);i.set_pc(m,i.labels['benchmark']);i.set_sp(m,sp);i.set_a(m,seed&255);i.set_x(m,(seed>>8)^0x79);i.set_y(m,(count^0x65)&255);i.set_p(m,0x20|((seed^count)&0xc7))
    for frame in i.frames:
     assert frame['size']<=256;load(m,frame['start'],fill,frame['size'])
    load(m,0x100+sp+1,fill,255-sp)
    for at,value in((0xc100,seed&255),(0xc101,seed>>8),(0xc102,count),(0xc110,(expected&255)^255),(0xc111,(expected>>8)^255),(0xc0ff,0x69),(0xc103,0x96),(0xc10f,0x5a),(0xc112,0xa5)):
     i.write(m,at,value)
    assert i.run(m,sp,200000)==0,(workload,seed,count,j,'run')
    r=i.regs(m);actual=i.read(m,0xc110)|(i.read(m,0xc111)<<8)
    assert actual==expected and r.sp==sp,(workload,seed,count,j,actual,expected,r.sp)
    assert all(i.read(m,a)==0xa5 for a in range(0x100+sp+1,0x200))
    assert [i.read(m,a)for a in(0xc0ff,0xc100,0xc101,0xc102,0xc103,0xc10f,0xc112)]==[0x69,seed&255,seed>>8,count,0x96,0x5a,0xa5]
    frames={f['owner']:bytes(i.read(m,a)for a in range(f['start'],f['end']))for f in i.frames}
    answers.append((r.a,r.x,r.y,r.p,r.sp,frames));cycles[j]+=r.cycles
   assert answers[0]==answers[1],(workload,seed,count,'machine/frame mismatch')
   cases+=1
  rows.append(dict(workload=workload,cases=cases,cycles=cycles));print(workload,cases,cycles,flush=True)
 finally:
  for i in images:i.close()
(w/'native.json').write_text(json.dumps(dict(cases=sum(r['cases']for r in rows),rows=rows,method='Every word seed at count 1 plus sixteen boundary seeds at all 256 counts, for both changed static images. Independent arithmetic oracles, exact A/X/Y/P/SP and owner-relative static-frame equality. Four hardware SP contexts; every live caller-stack byte, input bytes and port canaries preserved. Native run stops before outer benchmark RTS. Binary mode only; unused stack scratch excluded.',sha256={str(p):digest(p)for p in files}),indent=2)+'\n')
