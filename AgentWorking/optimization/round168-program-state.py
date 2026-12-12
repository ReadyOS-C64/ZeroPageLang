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
