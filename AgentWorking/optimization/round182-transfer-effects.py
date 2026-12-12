"""Exhaust real NMOS transfer/load byte values and incoming processor status."""
import ctypes as c,json,sys
from pathlib import Path
if not __debug__:raise SystemExit('Verification requires assertions')
sys.path.insert(0,'scripts');from optimization_report import digest
from verify_pointer_reuse import Image
w=Path('build/opt-after/round182');library=Path('build/opt-after/round13/peddle-profile.dylib');lib=c.CDLL(str(library.resolve()));source=w/'prototype/6.prg';im=Image(lib,source);m=im.machine;rows=[]
try:
 for name,src,dst,absolute,immediate,opcode in(('tax','a','x',0xae,0xa2,0xaa),('tay','a','y',0xac,0xa0,0xa8),('txa','x','a',0xad,0xa9,0x8a),('tya','y','a',0xad,0xa9,0x98)):
  for mode in('absolute','immediate'):
   for index,byte in enumerate([absolute,0,0x30]if mode=='absolute'else[immediate,0]):im.write(m,0x2000+index,byte)
   im.write(m,0x2100,opcode);pairs=0
   for value in range(256):
    im.write(m,0x3000,value)
    if mode=='immediate':im.write(m,0x2001,value)
    for status in range(256):
     regs=dict(a=(status+value+0x39)&255,x=(status^value^0xa5)&255,y=(status*3+value+0x17)&255);regs[src]=value;sp=(status+value*7)&255;out=[]
     for pc in(0x2000,0x2100):
      im.reset(m);im.set_a(m,regs['a']);im.set_x(m,regs['x']);im.set_y(m,regs['y']);im.set_p(m,status);im.set_sp(m,sp);im.set_pc(m,pc);before=im.regs(m);im.step(m);after=im.regs(m)
      assert after.pc==pc+(3 if mode=='absolute'else 2)if pc==0x2000 else after.pc==pc+1
      expected=dict(regs,**{dst:value});expected_p=(before.p&~0x82)|(value&0x80)|(2 if value==0 else 0)
      assert all(getattr(after,r)==v for r,v in expected.items())and after.p==expected_p and after.sp==sp,(name,mode,value,status,regs,after.p,expected_p)
      out.append((after.a,after.x,after.y,after.p,after.sp,after.cycles-before.cycles))
     assert out[0][:5]==out[1][:5]and out[0][5]==(4 if mode=='absolute'else 2)and out[1][5]==2
     pairs+=1
   rows.append(dict(transfer=name,source=src,destination=dst,operand=mode,paired_cases=pairs,cycles=[4 if mode=='absolute'else 2,2]));print(name,mode,pairs,'all byte/status seeds passed',flush=True)
finally:im.close()
(w/'transfer-effects.json').write_text(json.dumps(dict(status='green',paired_cases=sum(r['paired_cases']for r in rows),rows=rows,method='Real unchanged NMOS Peddle engine: all256 byte values × all256 incoming status seeds for each of four legal transfers, against both absolute and immediate loads. Vary non-source registers and every SP; compare exact A/X/Y/P/SP and the explicit NZ-only definition, including decimal/interrupt/carry/overflow inputs after normal hardware status normalization. Validate actual PC increments and4→2 absolute/2→2 immediate cycle counts. This instruction-domain check is separate from freshly executed original-source/hardware protocols; no new source inputs or inactive hardware exemption is inferred.',sha256={str(p):digest(p)for p in[Path(__file__),library,source,Path('third_party/peddle/zeropage_peddle.cpp'),Path('third_party/peddle/zeropage_peddle.h')]}),indent=2)+'\n')
