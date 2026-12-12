import ctypes,json,os,subprocess,sys
from pathlib import Path
if not __debug__:raise SystemExit('Verification requires assertions')
sys.path.insert(0,'scripts')
from verify_pointer_reuse import Image
from optimization_report import digest
w=Path('build/opt-after/round160');n=w/'native';libpath=Path('build/opt-after/round13/peddle-profile.dylib');lib=ctypes.CDLL(str(libpath.resolve()));rows=[];files=[Path(__file__),libpath,w/'zp64c-before',w/'zp64c-after'];env=dict(os.environ,ZEROPAGE_64TASS=str(Path('../zeropage-tooling/bin/64tass').resolve()))
defs={
 'word':('fn identity(v:u16) callconv(.stack) u16 { return v; }\nfn target(v:u16) callconv(.stack) u16 { return 0x8103-identity(v); }','65535','u16',0x8104,8,6),
 'byte':('fn identity(v:u8) callconv(.stack) u8 { return v; }\nfn target(v:u8) callconv(.stack) u8 { return 17-identity(v); }','255','u8',18,5,4),
 'mixed':('fn identity(v:u8) callconv(.stack) u8 { return v; }\nfn target(v:u8) callconv(.stack) u16 { return 256-identity(v); }','255','u16',1,6,4),
 'chain':('fn target(v:u16) callconv(.stack) u16 { return 256-(v+v); }','65535','u16',258,4,3),
 'zero':('fn identity() callconv(.stack) u16 { return 7; }\nfn target() callconv(.stack) u16 { return 256-identity(); }','','u16',249,4,2)}
for name,(body,args,ty,expected,oldNeed,newNeed)in defs.items():
 for cap in sorted({max(1,newNeed-1),max(1,newNeed),oldNeed}):
  for zp in (0xe0,0xf7):
   base=0xd000-cap;source=n/f'boundary-{name}-{cap}-{zp:x}.zp64'
   source.write_text(f'memory {{ region frames:c64 at {base} size {cap}; stack in frames zp sp {zp} fp {zp+2}; image prg {{ address_limit=0xc000; }} }}\n'+body+f'\nexport fn main() void {{ const result:{ty}=target({args});const status:*volatile u8=@ptrFromInt(0xc120); if(result=={expected}){{status.* = 5;}}else{{status.* = 2;}} }}\n');files.append(source);runs=[]
   for phase,need in (('before',oldNeed),('after',newNeed)):
    p=n/f'boundary-{name}-{cap}-{zp:x}-{phase}.prg';r=subprocess.run([str(w/('zp64c-'+phase)),'compile',str(source),'-o',str(p)],env=env,capture_output=True,text=True);assert r.returncode==0,r.stderr;files.extend(Path(str(p)+s)for s in ('','.asm','.labels','.zpmap.json'))
    image=Image(lib,p);m=image.machine
    try:
     image.reset(m);image.set_pc(m,image.labels['main']);image.set_sp(m,255);image.set_p(m,0x20);image.write(m,base-1,0x69);image.write(m,0xd000,0x96);peak=0;trap=image.labels.get('zeropage_stack_overflow_trap',-1)
     for _ in range(10000):
      regs=image.regs(m)
      if regs.pc in (trap,image.labels['zeropage_test_exit']):break
      if regs.pc in [image.labels.get(label,-1)for label in ('target','identity')]:
       top=image.read(m,zp)|image.read(m,zp+1)<<8;assert base<=top<=base+cap;peak=max(peak,top-base)
      assert image.read(m,regs.pc)!=0
      image.step(m)
     else:raise AssertionError('timeout')
     trapped=regs.pc==trap;assert trapped==(cap<need),(name,cap,phase,need,trapped)
     assert image.read(m,base-1)==0x69 and image.read(m,0xd000)==0x96
     if not trapped:assert image.read(m,0xc120)==5 and regs.sp==255 and peak==need,(name,phase,peak,need)
     runs.append(dict(trapped=trapped,cycles=regs.cycles,bytes=p.stat().st_size,software_peak=peak,sha256=digest(p)))
    finally:image.close()
   rows.append(dict(kind=name,capacity=cap,zp=zp,required=[oldNeed,newNeed],observed=runs));print(name,cap,hex(zp),runs,flush=True)
(n/'boundaries-proof.json').write_text(json.dumps(dict(status='green',paired_cases=len(rows),rows=rows,method='Fresh before/after complete CLI programs test actual overflow, exact fit and sufficient arenas at the D000 boundary using both E0/E2 and F7/F9 software pointers. Reverse word/byte/mixed nested calls, one-byte remaining inner slot arithmetic and a zero-byte parent calling a zero-byte child through a two-byte saved-FP link. Result status, allocated peak at each actual function entry, caller hardware SP and canaries on both sides of the declared arena are checked. Overflow outcomes intentionally differ where reclaimed storage makes the program fit.',sha256={str(p):digest(p)for p in files}),indent=2)+'\n')
