import ctypes,json,sys
from pathlib import Path
sys.path.insert(0,'scripts');from verify_pointer_reuse import Image
from optimization_report import digest
w=Path('build/opt-after/round175');p=w/'public';libpath=Path('build/opt-after/round13/peddle-profile.dylib');lib=ctypes.CDLL(str(libpath.resolve()));images=[p/(f'stack-{phase}.prg') for phase in('before','after')];data=[i.read_bytes() for i in images];assert len(data[0])==len(data[1]) and data[0][:2]==data[1][:2];origin=int.from_bytes(data[0][:2],'little');edited={origin+i-2 for i,(a,b) in enumerate(zip(*data,strict=True)) if a!=b};assert len(edited)==3;files=[Path(__file__),libpath,Path('examples/benchmarks/calls/public_shift_stack.zp64')];rows=[]
for prefix in(253,254):
 for value in(0,255):
  phases=[]
  for image in images:
   im=Image(lib,image);m=im.machine
   try:
    im.reset(m);im.set_pc(m,im.labels['invoke']);im.set_sp(m,0xf9);im.set_p(m,0x20);im.write(m,1,0x37);im.write(m,0x1fa,0xff);im.write(m,0x1fb,0xcd);im.write(m,im.labels['invoke_value'],value)
    sp=0xc800+prefix
    for a,v in((0xf7,sp&255),(0xf8,sp>>8),(0xf9,sp&255),(0xfa,sp>>8),(0xc7ff,0x69),(0xc900,0x96)):im.write(m,a,v)
    kernels=0;peak=0
    for _ in range(10000):
     r=im.regs(m)
     if r.pc in(0xce00,im.labels['zeropage_stack_overflow_trap']):break
     if r.pc==im.labels['widened']:kernels+=1
     if r.pc in(im.labels['throughStack'],im.labels['widened']):peak=max(peak,(im.read(m,0xf7)|im.read(m,0xf8)<<8)-0xc800)
     assert im.read(m,r.pc)!=0;im.step(m)
    else:raise AssertionError('timeout')
    trap=r.pc==im.labels['zeropage_stack_overflow_trap'];assert trap==(prefix==254) and kernels==(0 if trap else 1)
    assert im.read(m,0xc7ff)==0x69 and im.read(m,0xc900)==0x96
    if not trap:assert (r.a|(r.x<<8))==2*value+1 and r.sp==0xfb and (im.read(m,0xf7)|(im.read(m,0xf8)<<8))==sp and (im.read(m,0xf9)|(im.read(m,0xfa)<<8))==sp and peak==256,(prefix,value,r.a,r.x,r.sp,peak)
    import hashlib
    ram=bytes(im.read(m,a) for a in range(65536) if a not in edited);phases.append(dict(trap=trap,kernel_calls=kernels,peak=peak,cycles=r.cycles,registers=[r.a,r.x,r.y,r.p,r.sp],ram_except_three_opcode_bytes=hashlib.sha256(ram).hexdigest()))
   finally:im.close()
  for key in('trap','kernel_calls','peak','registers','ram_except_three_opcode_bytes'):assert phases[0][key]==phases[1][key],(prefix,value,key)
  assert phases[1]['cycles']<=phases[0]['cycles'];rows.append(dict(prefix=prefix,value=value,observed=phases));print(prefix,value,phases,flush=True)
for image in images:files.extend(Path(str(image)+suffix) for suffix in('','.asm','.labels','.zpmap.json'))
(p/'boundaries-proof.json').write_text(json.dumps(dict(status='green',paired_cases=len(rows),rows=rows,changed_opcode_addresses=sorted(edited),method='Exact-fit public software caller prefix253 allocates one typed parameter plus a two-byte saved-FP bridge link and succeeds; prefix254 traps before entering the static kernel. Inputs0/255 exercise both carry outcomes. All registers, both arena canaries, restored successful SP/FP, hardware state and all64KiB except the exact three changed opcode bytes compare physically. No arena/hardware-stack mask or return-token normalization is used.',sha256={str(f):digest(f) for f in files}),indent=2)+'\n')
