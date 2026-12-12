import ctypes,json,sys
from pathlib import Path
sys.path.insert(0,'scripts');sys.path.insert(0,'build/opt-after/round178/native');from program_state import Trace,Timing
from verify_pointer_reuse import Image
from optimization_report import digest
w=Path('build/opt-after/round178');p=w/'public';libpath=Path('build/opt-after/round13/peddle-profile.dylib');lib=ctypes.CDLL(str(libpath.resolve()));images=[p/(f'word_bounded-stack-{phase}.prg') for phase in('before','after')];data=[i.read_bytes() for i in images];assert len(data[0])-len(data[1])==3 and data[0][:2]==data[1][:2];origin=int.from_bytes(data[0][:2],'little');extent=(origin,origin+max(map(len,data))-2);files=[Path(__file__),Path('build/opt-after/round178/native/program_state.py'),libpath,Path('examples/benchmarks/calls/word_bounded_shift_stack.zp64')];rows=[]
for prefix in(252,253):
 for value in(0,65535):
  phases=[]
  for image in images:
   im=Image(lib,image);m=im.machine
   try:
    im.reset(m);im.set_pc(m,im.labels['invoke']);im.set_sp(m,0xf9);im.set_p(m,0x20);im.write(m,1,0x37);im.write(m,0x1fa,0xff);im.write(m,0x1fb,0xcd);im.write(m,im.labels['invoke_value'],value&255);im.write(m,im.labels['invoke_value']+1,value>>8)
    sp=0xc800+prefix
    for a,v in((0xf7,sp&255),(0xf8,sp>>8),(0xf9,sp&255),(0xfa,sp>>8),(0xc7ff,0x69),(0xc900,0x96)):im.write(m,a,v)
    kernels=0;peak=0;trace=Trace(im,extent);timing=Timing(im)
    for _ in range(10000):
     r=im.regs(m)
     if r.pc in(0xce00,im.labels['zeropage_stack_overflow_trap']):break
     if r.pc==im.labels['widened']:kernels+=1
     if r.pc in(im.labels['throughStack'],im.labels['widened']):peak=max(peak,(im.read(m,0xf7)|im.read(m,0xf8)<<8)-0xc800)
     assert im.read(m,r.pc)!=0;trace.before(r);im.step(m);timing.step(r,im.regs(m))
    else:raise AssertionError('timeout')
    trap=r.pc==im.labels['zeropage_stack_overflow_trap'];assert trap==(prefix==253) and kernels==(0 if trap else 1)
    assert im.read(m,0xc7ff)==0x69 and im.read(m,0xc900)==0x96
    if not trap:assert (r.a|(r.x<<8))==2*(value&127) and r.sp==0xfb and (im.read(m,0xf7)|(im.read(m,0xf8)<<8))==sp and (im.read(m,0xf9)|(im.read(m,0xfa)<<8))==sp and peak==256,(prefix,value,r.a,r.x,r.sp,peak)
    phases.append(dict(trap=trap,kernel_calls=kernels,peak=peak,cycles=r.cycles,state=trace.snapshot(r,'trap' if trap else 'exit'),timing=dict(timing.categories)))
   finally:im.close()
  for key in('trap','kernel_calls','peak','state'):assert phases[0][key]==phases[1][key],(prefix,value,key)
  assert phases[0]['cycles']-phases[1]['cycles']==(0 if prefix==253 else 6);rows.append(dict(prefix=prefix,value=value,observed=phases));print(prefix,value,phases,flush=True)
for image in images:files.extend(Path(str(image)+suffix) for suffix in('','.asm','.labels','.zpmap.json'))
(p/'boundaries-proof.json').write_text(json.dumps(dict(status='green',paired_cases=len(rows),rows=rows,method='Exact-fit public software caller prefix252 allocates two typed parameter bytes plus a two-byte saved-FP bridge link and succeeds; prefix253 traps before entering the static kernel. Inputs0/65535 exercise both carry outcomes. All registers, both arena canaries and restored successful SP/FP agree. All fixed/arena RAM compares physically; retained resident sections map by actual source identities. Hardware bytes compare exactly except actual JSR return addresses normalized by their actual call event; PHA/PHP overwrites clear that identity. The stricter native public matrix separately validates actual JSR push bytes and every ordered hardware access. Success saves6cycles, overflow timing is unchanged.',sha256={str(f):digest(f) for f in files}),indent=2)+'\n')
