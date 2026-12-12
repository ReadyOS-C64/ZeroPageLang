import ctypes,hashlib,json,os,subprocess,sys
from pathlib import Path
if not __debug__:raise SystemExit('Verification requires assertions')
sys.path.insert(0,'scripts')
from verify_pointer_reuse import Image
from call_calibration_protocol import oracle
from optimization_report import digest
from program_state import Trace,Timing
from support import pair
w=Path('build/opt-after/round189');n=w/'native';libpath=Path('build/opt-after/round13/peddle-profile.dylib');lib=ctypes.CDLL(str(libpath.resolve()));original=Path('examples/benchmarks/calls/nested_stack.zp64');files=[Path(__file__),Path(__file__).with_name('program_state.py'),libpath,original,w/'zp64c-before',w/'zp64c-after'];rows=[]
for capacity in (19,20):
 for zp in (0xe0,0xf7):
  for count in (0,1,255):
   name=f'overflow-{capacity}-{zp:x}-{count}';base=0xc8fd;expected=oracle('nested',65535,count)
   text=original.read_text().replace('at 0xc800 size 256',f'at {base} size {capacity}').replace('stack in frames;',f'stack in frames zp sp {zp} fp {zp+2};')
   text=text.replace('export fn main() void { benchmark(); }',f'export fn main() void {{const seed:*volatile u16=@ptrFromInt(0xc100);const count:*volatile u8=@ptrFromInt(0xc102);const output:*volatile u16=@ptrFromInt(0xc110);const status:*volatile u8=@ptrFromInt(0xc120);seed.* = 65535;count.* = {count};status.* = 0;benchmark();if(output.* == {expected}){{status.* = 5;}}else{{status.* = 2;}}}}')
   source=n/(name+'.zp64');source.write_text(text);files.append(source);runs=[];images=[]
   for phase in ('before','after'):
    p=n/(name+'-'+phase+'.prg');r=subprocess.run([str(w/('zp64c-'+phase)),'compile',str(source),'-o',str(p)],capture_output=True,text=True,env=dict(os.environ,ZEROPAGE_64TASS=str(Path('../zeropage-tooling/bin/64tass').resolve())));assert r.returncode==0,r.stderr;files.extend(Path(str(p)+s)for s in ('','.asm','.labels','.zpmap.json'));images.append(p)
   bundle=pair(name,source,images);files+=bundle['files']
   for phase,p in enumerate(images):
    image=Image(lib,p);m=image.machine
    try:
     image.reset(m);image.set_pc(m,image.labels['main']);image.set_sp(m,255);image.set_p(m,0x20);image.write(m,base-1,0x69);image.write(m,base+capacity,0x96);peak=0;trap=image.labels.get('zeropage_stack_overflow_trap',-1)
     old=n/(name+'-before.prg');raw=old.read_bytes();origin=int.from_bytes(raw[:2],'little');trace=Trace(image,(origin,origin+len(raw)-2),bundle,phase);timing=Timing(image)
     for _ in range(200000):
      regs=image.regs(m)
      if regs.pc in (trap,image.labels['zeropage_test_exit']):break
      if regs.pc in [image.labels[label]for label in ('workload_mix','workload_update')]:
       top=image.read(m,zp)|image.read(m,zp+1)<<8;assert base<=top<=base+capacity;peak=max(peak,top-base)
      assert image.read(m,regs.pc)!=0
      trace.before(regs);image.step(m);timing.step(regs,image.regs(m))
     else:raise AssertionError('timeout')
     trapped=regs.pc==trap;assert trapped==(capacity<20 and count!=0),(name,phase,trapped)
     assert image.read(m,base-1)==0x69 and image.read(m,base+capacity)==0x96
     if not trapped:assert image.read(m,0xc120)==5 and regs.sp==255 and peak==(20 if count else 0),(name,phase,peak)
     state=trace.snapshot(regs,'trap'if trapped else'exit')
     runs.append(dict(trapped=trapped,cycles=regs.cycles,bytes=p.stat().st_size,software_peak=peak,state=state,timing=dict(timing.categories),branch_pages=dict(timing.branch_pages),sha256=digest(p)))
    finally:image.close()
   assert runs[1]['bytes']<=runs[0]['bytes']
   deltas={key:runs[1]['timing'].get(key,0)-runs[0]['timing'].get(key,0)for key in set(runs[0]['timing'])|set(runs[1]['timing'])}
   assert sum(deltas.values())==runs[1]['cycles']-runs[0]['cycles']
   if runs[1]['cycles']>runs[0]['cycles']:
    assert count==0 and deltas.get('branch_page')==1 and all(value==0 for key,value in deltas.items()if key!='branch_page'),(name,deltas)

   for key in ('trapped','software_peak','state'):assert runs[1][key]==runs[0][key],(name,key)
   rows.append(dict(capacity=capacity,zp=zp,count=count,observed=runs,category_deltas=deltas));print(name,runs,flush=True)
(n/'overflow-proof.json').write_text(json.dumps(dict(status='green',paired_cases=len(rows),rows=rows,method='Complete original nested programs with runtime volatile inputs and independent integer oracle, seven-byte helper inside a larger active caller. Nineteen-byte arena must trap at nonzero counts; twenty-byte exact-fit arena must finish. Zero iterations allocate nothing. Count one and FF, both E0/E2 and F7/F9 at C8FD, actual callee allocation peaks, hardware restoration, result status and both arena canaries checked. Terminal A/X/Y/P/SP, semantic stop label, call sequence, fixed RAM, private arena and relocated resident data agree. Every hardware-stack byte is checked: only actual JSR return-byte cells are normalized to their call event; PHA/PHP overwrites restore exact data comparison. Image extents and return PCs may shrink/move; no data byte is guessed to be a code pointer. Proved pointer loads can specialize in a retained capacity guard even on a trapping path. Per-instruction categories retain and exactly attribute any zero-count one-cycle slowdown to branch page placement. Trap entry is observed before executing BRK; no claim about KERNAL BRK handler timing.',sha256={str(p):digest(p)for p in files}),indent=2)+'\n')
