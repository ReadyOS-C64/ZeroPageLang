"""Compare pure whole-program state while accounting for moved image/return PCs."""
import hashlib,json
from pathlib import Path

class Trace:
 def __init__(self,image,extent):
  self.image=image;self.extent=extent;self.return_cells={};self.calls=[]
  self.sections=json.loads(Path(str(image.path)+'.zpmap.json').read_text())['sections']
  self.functions={s['start']:s['owner']for s in self.sections if s['kind']=='code'and s['start']is not None}
 def before(self,regs):
  im=self.image;m=im.machine;op=im.read(m,regs.pc)
  if op==0x20:
   target=im.read(m,regs.pc+1)|(im.read(m,regs.pc+2)<<8)
   name=self.functions.get(target)
   if name is None:
    names=sorted(k for k,v in im.labels.items()if v==target);assert names,(hex(target),self.image.path);name=names[0]
   event=len(self.calls);self.calls.append(name)
   self.return_cells[0x100+regs.sp]=[event,1]
   self.return_cells[0x100+((regs.sp-1)&255)]=[event,0]
  elif op in (0x48,0x08):self.return_cells.pop(0x100+regs.sp,None)
 def snapshot(self,regs,stop):
  im=self.image;m=im.machine;lower,upper=self.extent
  physical=bytes(im.read(m,a)for a in range(65536)if not lower<=a<upper and not 0x100<=a<0x200)
  hardware=[self.return_cells.get(a,im.read(m,a))for a in range(0x100,0x200)]
  resident=[]
  for s in self.sections:
   if s['kind']=='code'or s['start']is None or not s['size']:continue
   values=bytes(im.read(m,a)for a in range(s['start'],s['end']))
   resident.append(dict(owner=s['owner'],kind=s['kind'],size=s['size'],labels=s['labels'],sha256=hashlib.sha256(values).hexdigest()))
  return dict(stop=stop,registers={key:getattr(regs,key)for key in ('a','x','y','p','sp')},physical_ram_sha256=hashlib.sha256(physical).hexdigest(),hardware_stack_sha256=hashlib.sha256(json.dumps(hardware).encode()).hexdigest(),resident=resident,call_count=len(self.calls),calls_sha256=hashlib.sha256(json.dumps(self.calls).encode()).hexdigest())

class Timing:
 branches={0x10:(0x80,False),0x30:(0x80,True),0x50:(0x40,False),0x70:(0x40,True),0x90:(1,False),0xb0:(1,True),0xd0:(2,False),0xf0:(2,True)}
 indexed={0x19,0x1d,0x39,0x3d,0x59,0x5d,0x79,0x7d,0xb9,0xbd,0xbc,0xbe,0xd9,0xdd,0xf9,0xfd}
 indirect={0x11,0x31,0x51,0x71,0xb1,0xd1,0xf1}
 def __init__(self,image):
  import collections
  self.image=image;self.categories=collections.Counter();self.branch_pages=collections.Counter()
 def step(self,before,after):
  im=self.image;m=im.machine;pc=before.pc;op=im.read(m,pc);cycles=after.cycles-before.cycles
  if op in self.branches:
   mask,want=self.branches[op];taken=bool(before.p&mask)==want;offset=im.read(m,pc+1);offset=offset-256 if offset>=128 else offset;target=(pc+2+offset)&65535
   assert after.pc==(target if taken else(pc+2)&65535)
   extra=cycles-2-int(taken);assert extra in(0,1);self.categories['branch_base']+=2+int(taken);self.categories['branch_page']+=extra
   if extra:self.branch_pages[pc]+=extra
  elif op in self.indexed:
   extra=cycles-4;assert extra in(0,1);self.categories['indexed_base']+=4;self.categories['indexed_page']+=extra
  elif op in self.indirect:
   extra=cycles-5;assert extra in(0,1);self.categories['indexed_base']+=5;self.categories['indexed_page']+=extra
  elif op==0x4c:self.categories['JMP_absolute']+=cycles
  else:self.categories['other']+=cycles
