"""Compare pure whole-program state while accounting for moved image/return PCs."""
import hashlib,json
from pathlib import Path

class Trace:
 def __init__(self,image,extent,bundle=None,phase=0):
  self.image=image;self.extent=extent;self.return_cells={};self.calls=[]
  self.locals=LocalValues(image,bundle,phase) if bundle else None
  self.sections=json.loads(Path(str(image.path)+'.zpmap.json').read_text())['sections']
  self.functions={s['start']:s['owner']for s in self.sections if s['kind']=='code'and s['start']is not None}
 def before(self,regs):
  if self.locals:self.locals.before(regs)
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
  physical=bytes(self.locals.final_byte(a) if self.locals else im.read(m,a) for a in range(65536)if not lower<=a<upper and not 0x100<=a<0x200)
  hardware=[self.return_cells.get(a,im.read(m,a))for a in range(0x100,0x200)]
  resident=[]
  for s in self.sections:
   if s['kind']=='code'or s['start']is None or not s['size']:continue
   removed=[]
   if self.locals:removed=[c for c in self.locals.cells if not c['kind'] and c['allocated']==[True,False] and self.locals.phase==0 and s['kind']=='static_frame' and s['owner']=='function:'+c['owner']]
   dropped={c['old']+b for c in removed for b in range(c['size'])}
   values=bytes(im.read(m,a) for a in range(s['start'],s['end']) if a not in dropped)
   if not values:continue
   labels=[label for label in s['labels'] if label not in {c['name'] for c in removed}]
   resident.append(dict(owner=s['owner'],kind=s['kind'],size=len(values),labels=labels,sha256=hashlib.sha256(values).hexdigest()))
  return dict(logical_locals=self.locals.snapshot() if self.locals else None,stop=stop,registers={key:getattr(regs,key)for key in ('a','x','y','p','sp')},physical_ram_sha256=hashlib.sha256(physical).hexdigest(),hardware_stack_sha256=hashlib.sha256(json.dumps(hardware).encode()).hexdigest(),resident=resident,call_count=len(self.calls),calls_sha256=hashlib.sha256(json.dumps(self.calls).encode()).hexdigest())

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

class LocalValues:
 """Source assignments plus precise final last-writer normalization, no arena mask."""
 def __init__(self,image,bundle,phase):
  self.image=image;self.bundle=bundle;self.phase=phase;self.cells=bundle['assignments']['cells'];self.active=[];self.activations=[];self.assignments=[];self.boundaries=[];self.previous=None
  self.at={c['old' if phase==0 else 'new']+b:(ci,b) for ci,c in enumerate(self.cells) if c['allocated'][phase] for b in range(c['size'])}
  self.markers={};self.controls={}
  for ph,pc,ci,b,reg,order in bundle['assignments']['markers']:
   if ph==phase:self.markers.setdefault(pc,[]).append((ci,b,reg,order))
  for ph,pc,target,order in bundle['assignments']['controls']:
   if ph==phase:self.controls[pc]=(target,order)
  self.metadata=bundle['metadata'][phase];self.fp=self.metadata['zp_fp'];self.sp=self.metadata['zp_sp'];self.frames=bundle['frames'];self.entries={f[1+phase]:i for i,f in enumerate(self.frames)}
  self.last={};self.initial={a:self.read(a) for a in self.at}
  self.static_shadow={(ci,b):self.read(c['old' if phase==0 else 'new']+b) if c['allocated'][phase] else 0 for ci,c in enumerate(self.cells) if not c['kind'] for b in range(c['size'])}
 def read(self,a):return self.image.read(self.image.machine,a&65535)
 def word(self,a):return self.read(a)|self.read(a+1)<<8
 def assign(self,ci,b,value,physical):
  c=self.cells[ci];activation=0
  if c['kind']:
   assert self.active;frame=self.active[-1];assert frame['fi']==c['fi'] and frame['base']==c['fp'] and self.word(self.fp)==frame['base'] and self.word(self.sp)==frame['base']+frame['size']
   activation=frame['id'];frame['values'][(ci,b)]=value
  address=c['old' if self.phase==0 else 'new']+b;event=(ci,b,value,activation);key=address if c['kind'] else ('static',ci,b);self.last[key]=(event,physical);self.assignments.append(event)
  if not c['kind']:self.static_shadow[(ci,b)]=value
 def effective_read(self,r,op):
  pc=r.pc;zp=self.read(pc+1);absolute=self.word(pc+1)
  if op&3==1 and op&0xe0!=0x80:
   mode=(op>>2)&7
   if mode==0:p=(zp+r.x)&255;return self.read(p)|self.read((p+1)&255)<<8
   if mode==1:return zp
   if mode==2:return None
   if mode==3:return absolute
   if mode==4:return ((self.read(zp)|self.read((zp+1)&255)<<8)+r.y)&65535
   if mode==5:return (zp+r.x)&255
   if mode==6:return (absolute+r.y)&65535
   if mode==7:return (absolute+r.x)&65535
  if op in (0xa6,0xa4,0x24,0xc4,0xe4,0x06,0x26,0x46,0x66,0xc6,0xe6):return zp
  if op in (0xae,0xac,0x2c,0xcc,0xec,0x0e,0x2e,0x4e,0x6e,0xce,0xee):return absolute
  if op==0xb6:return (zp+r.y)&255
  if op in (0xb4,0x16,0x36,0x56,0x76,0xd6,0xf6):return (zp+r.x)&255
  if op==0xbe:return (absolute+r.y)&65535
  if op in (0xbc,0x1e,0x3e,0x5e,0x7e,0xde,0xfe):return (absolute+r.x)&65535
  return None
 def before(self,r):
  op=self.read(r.pc);incoming=0
  if self.previous:
   pc,prevop,p=self.previous
   if pc in self.controls:
    target,order=self.controls[pc];taken=prevop in(0x20,0x4c)
    if prevop in Timing.branches:
     mask,want=Timing.branches[prevop];taken=bool(p&mask)==want
    if taken:assert r.pc==target;incoming=order+1
  if r.pc in self.entries:
   fi=self.entries[r.pc];f=self.frames[fi];base=self.word(self.fp);size=f[3+self.phase];sp=self.word(self.sp)
   assert sp==base+size and self.metadata['stack_base']<=base and sp<=self.metadata['stack_base']+self.metadata['stack_capacity']
   if self.active:
    parent=self.active[-1];assert base==parent['base']+parent['size']+2 and self.word(base-2)==parent['base']
   activation=len(self.activations);self.activations.append(fi);self.active.append(dict(fi=fi,base=base,size=size,hw=r.sp,id=activation,values={}))
  for ci,b,reg,order in self.markers.get(r.pc,[]):
   if incoming>order+1:continue
   assert self.cells[ci]['virtual'][self.phase];self.assign(ci,b,(r.a,r.x,r.y)[reg],False)
  assert r.pc not in self.at and self.effective_read(r,op) not in self.at
  if op in (0x8d,0x8e,0x8c):
   address=self.word(r.pc+1)
   if address in self.at:
    ci,b=self.at[address];assert not self.cells[ci]['virtual'][self.phase];self.assign(ci,b,{0x8d:r.a,0x8e:r.x,0x8c:r.y}[op],True)
  if op in(0x20,0x60):
   selected=[]
   for f in self.active:
    selected.append((f['id'],sorted((ci,b,v if self.cells[ci]['virtual'][self.phase] else self.read(f['base']+self.cells[ci]['offset']+b)) for (ci,b),v in f['values'].items())))
   self.boundaries.append((op,r.a,r.x,r.y,r.p,r.sp,selected,sorted((ci,b,v) for (ci,b),v in self.static_shadow.items())))
  if op==0x60 and self.active and r.sp==self.active[-1]['hw']:self.active.pop()
  self.previous=(r.pc,op,r.p)
 def final_byte(self,address):
  if address not in self.at:return self.read(address)
  ci,b=self.at[address];c=self.cells[ci]
  if not c['kind']:return self.read(address)
  if address not in self.last:
   assert self.read(address)==self.initial[address];return self.read(address)
  event,physical=self.last[address]
  assert physical!=c['virtual'][self.phase]
  if physical:assert self.read(address)==event[2]
  else:assert self.read(address)==self.initial[address]
  return event[2]
 def snapshot(self):
  for address,(ci,b) in self.at.items():
   c=self.cells[ci]
   if not c['kind'] and c['virtual'][self.phase]:assert self.read(address)==self.initial[address]
  return dict(activations=self.activations,assignment_count=len(self.assignments),assignment_sha256=hashlib.sha256(json.dumps(self.assignments).encode()).hexdigest(),boundary_count=len(self.boundaries),boundary_sha256=hashlib.sha256(json.dumps(self.boundaries).encode()).hexdigest(),last_values=sorted((ci,b,value,activation) for (ci,b,value,activation),physical in self.last.values()))
