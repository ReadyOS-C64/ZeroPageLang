"""Independent exact-text, closed-CFG and typed-publication inline certificate."""
import json,re,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from optimization_report import digest
from source_inventory import record_parameters
SECTION=re.compile(r'; zeropage_section_begin owner=function:(\w+) kind=code(?: .*)?')
BEGIN=re.compile(r'; zeropage_inline_begin function=(\w+)');END=re.compile(r'; zeropage_inline_end function=(\w+)')
INST=re.compile(r'(\w+)(?:\s+(.*))?');BRANCH=set('bcc bcs beq bne bmi bpl bvc bvs'.split())
OPS={}
def enroll(op,width,*codes):
 for code in codes:assert code not in OPS;OPS[code]=(op,width)
for op,codes in {'lda':[0xa1,0xa5,0xa9,0xb1,0xb5],'ldx':[0xa2,0xa6,0xb6],'ldy':[0xa0,0xa4,0xb4],'sta':[0x81,0x85,0x91,0x95],'stx':[0x86,0x96],'sty':[0x84,0x94],'adc':[0x61,0x65,0x69,0x71,0x75],'sbc':[0xe1,0xe5,0xe9,0xf1,0xf5],'and':[0x21,0x25,0x29,0x31,0x35],'ora':[0x01,0x05,0x09,0x11,0x15],'eor':[0x41,0x45,0x49,0x51,0x55],'cmp':[0xc1,0xc5,0xc9,0xd1,0xd5],'cpx':[0xe0,0xe4],'cpy':[0xc0,0xc4],'bit':[0x24],'inc':[0xe6,0xf6],'dec':[0xc6,0xd6],'asl':[0x06,0x16],'lsr':[0x46,0x56],'rol':[0x26,0x36],'ror':[0x66,0x76]}.items():enroll(op,2,*codes)
for op,codes in {'lda':[0xad,0xb9,0xbd],'ldx':[0xae,0xbe],'ldy':[0xac,0xbc],'sta':[0x8d,0x99,0x9d],'stx':[0x8e],'sty':[0x8c],'adc':[0x6d,0x79,0x7d],'sbc':[0xed,0xf9,0xfd],'and':[0x2d,0x39,0x3d],'ora':[0x0d,0x19,0x1d],'eor':[0x4d,0x59,0x5d],'cmp':[0xcd,0xd9,0xdd],'cpx':[0xec],'cpy':[0xcc],'bit':[0x2c],'inc':[0xee,0xfe],'dec':[0xce,0xde],'asl':[0x0e,0x1e],'lsr':[0x4e,0x5e],'rol':[0x2e,0x3e],'ror':[0x6e,0x7e],'jsr':[0x20],'jmp':[0x4c,0x6c]}.items():enroll(op,3,*codes)
for op,code in [('tax',0xaa),('tay',0xa8),('txa',0x8a),('tya',0x98),('tsx',0xba),('txs',0x9a),('inx',0xe8),('dex',0xca),('iny',0xc8),('dey',0x88),('pha',0x48),('pla',0x68),('php',0x08),('plp',0x28),('clc',0x18),('sec',0x38),('clv',0xb8),('cld',0xd8),('sed',0xf8),('cli',0x58),('sei',0x78),('nop',0xea),('asl',0x0a),('lsr',0x4a),('rol',0x2a),('ror',0x6a),('rts',0x60),('rti',0x40),('brk',0x00)]:enroll(op,1,code)
for op,code in [('bcc',0x90),('bcs',0xb0),('beq',0xf0),('bne',0xd0),('bmi',0x30),('bpl',0x10),('bvc',0x50),('bvs',0x70)]:enroll(op,2,code)
def sections(lines):
 result={};active=None
 for i,line in enumerate(lines):
  if m:=SECTION.fullmatch(line.strip()):assert active is None;active=m[1],i
  elif active and line.strip().startswith('; zeropage_section_end '):
   name,first=active;assert name not in result and lines[first+1].strip()==name+':';result[name]=(first,i+1);active=None
 assert active is None;return result
def instruction(line):
 m=INST.fullmatch(line.strip())
 return(m[1],m[2]or'')if m and m[1]in{v[0]for v in OPS.values()}else None
def contexts(lines):
 stack=[];result=[]
 for line in lines:
  text=line.strip()
  if m:=re.fullmatch(r'; zeropage_section_begin owner=(\S+) kind=code(?: .*)?',text):assert not stack;stack=[m[1].removeprefix('function:')]
  elif text.startswith('; zeropage_section_end ')and ' kind=code'in text:assert len(stack)==1;stack=[]
  elif m:=BEGIN.fullmatch(text):assert stack;stack.append(m[1])
  elif m:=END.fullmatch(text):assert len(stack)>1 and stack[-1]==m[1];stack.pop()
  if text.startswith('; zeropage_private_'):
   fields=dict(t.split('=')for t in text.split()[2:]);assert stack
   expected=fields['caller']if text.startswith('; zeropage_private_parameter_store ')else fields['owner']
   assert stack[-1]==expected,('logical source owner differs',text,stack)
  result.append(tuple(stack))
 assert not stack;return result
def shape(before,after):
 old,new=before.splitlines(),after.splitlines();old_contexts,new_contexts=contexts(old),contexts(new);os,ns=sections(old),sections(new);removed=os.keys()-ns.keys();assert ns.keys()<=os.keys();edits={};plans=[]
 for name in sorted(removed):
  first,end=os[name];entry=first+1;actual=[i for i in range(entry+1,end-1)if instruction(old[i])];assert actual and instruction(old[actual[-1]])==('rts','');ret=actual[-1]
  assert all(instruction(old[i])[0]not in('jsr','rts','rti','brk','pha','pla','php','plp','tsx','txs','cli','sei','cld','sed')for i in actual[:-1])
  labels={old[i].strip()[:-1]:i for i in range(entry+1,ret)if re.fullmatch(r'\w+:',old[i].strip())};assert len(labels)==sum(bool(re.fullmatch(r'\w+:',old[i].strip()))for i in range(entry+1,ret))
  for label in labels:assert sum(line.strip()==label+':'for line in old)==1
  for i in actual[:-1]:
   op,arg=instruction(old[i])
   if op in BRANCH|{'jmp'}:assert arg in labels
  callers=[]
  for i,line in enumerate(old):
   if not line.strip()or line.lstrip().startswith(';'):continue
   p=instruction(line)
   if i!=entry and re.search(r'(?<!\w)'+re.escape(name)+r'(?!\w)',line):assert p==('jsr',name);callers.append(i)
   for label in labels:
    if line.strip()==label+':':continue
    if re.search(r'(?<!\w)'+re.escape(label)+r'(?!\w)',line):assert entry<i<ret and p and p[0]in BRANCH|{'jmp'}and p[1]==label
  assert len(callers)==1 and callers[0]not in range(first,end);call=callers[0]
  assert first not in edits and call not in edits;edits[first]=(end,[]);insert=[(None,'; zeropage_inline_begin function='+name)]+[(i,old[i])for i in range(entry+1,ret)]+[(None,'; zeropage_inline_end function='+name)];edits[call]=(call+1,insert);plans.append(dict(name=name,first=first,end=end,entry=entry,ret=ret,call=call,body_first=entry+1,body_end=ret))
 tokens=[];i=0
 while i<len(old):
  if i in edits:end,insert=edits[i];tokens+=insert;i=end
  else:tokens.append((i,old[i]));i+=1
 wanted=[(i,t.strip())for i,t in tokens if t.strip()];got=[(i,t.strip())for i,t in enumerate(new)if t.strip()];assert len(wanted)==len(got),('changed token count',len(wanted),len(got));mapping={};new_markers=[]
 for (oi,text),(ni,actual)in zip(wanted,got,strict=True):
  assert text==actual,('non-inline edit',oi,ni,text,actual)
  if oi is not None:mapping[oi]=ni
  else:new_markers.append((ni,text))
 for p in plans:
  start=[i for i,t in new_markers if t=='; zeropage_inline_begin function='+p['name']];stop=[i for i,t in new_markers if t=='; zeropage_inline_end function='+p['name']];assert len(start)==len(stop)==1 and start[0]<stop[0];p.update(new_begin=start[0],new_end=stop[0])
 return dict(old=old,new=new,plans=plans,mapping=mapping,old_contexts=old_contexts,new_contexts=new_contexts)
def labels(path):return{m[2]:int(m[1],16)for line in Path(str(path)+'.labels').read_text().splitlines()if(m:=re.fullmatch(r'al ([0-9a-fA-F]+) \.(.+)',line))}
def bind(name,source,images,out,entry="benchmark"):
 out.mkdir(exist_ok=True);texts=[Path(str(p)+'.asm').read_text()for p in images];assert not any('; inline asm'in text for text in texts);edit=shape(*texts);maps=[json.loads(Path(str(p)+'.zpmap.json').read_text())for p in images];bounds=(min(int.from_bytes(p.read_bytes()[:2],'little')for p in images),max(int.from_bytes(p.read_bytes()[:2],'little')+p.stat().st_size-2 for p in images));catalog,files=record_parameters(source,out/(name+'-types.json'),bounds=bounds);files=[Path(__file__),*files];assert catalog['closed_program']and catalog['stack_unobserved']and catalog['image_unobserved'];functions={f['name']:f for f in catalog['functions']}
 for p in edit['plans']:assert functions[p['name']]['root_reason']is None and functions[p['name']]['policy']=='static'
 labs=[];annotated=[];raws=[]
 for phase,lines in enumerate((edit['old'],edit['new'])):
  text=''.join(f'zeropage_bisim_line_{i}:\n'+line+'\n'for i,line in enumerate(lines)if instruction(line)or BEGIN.fullmatch(line.strip())or END.fullmatch(line.strip())or re.fullmatch(r'\w+:',line.strip()))
  # Preserve every original line; only add zero-byte measurement anchors.
  text=''.join((f'zeropage_bisim_line_{i}:\n'if instruction(line)or BEGIN.fullmatch(line.strip())or END.fullmatch(line.strip())or re.fullmatch(r'\w+:',line.strip())else'')+line+'\n'for i,line in enumerate(lines))
  asm=out/(name+f'-{phase}.asm');asm.write_text(text);prg=asm.with_suffix('.prg');q=subprocess.run([str(Path('../zeropage-tooling/bin/64tass').resolve()),'--m65xx','--cbm-prg','--vice-labels','-l',str(prg)+'.labels','-o',str(prg),str(asm)],capture_output=True,text=True);log=asm.with_suffix('.log');log.write_text(q.stdout+q.stderr);assert q.returncode==0,q.stderr;assert prg.read_bytes()==images[phase].read_bytes();labs.append(labels(prg));annotated.append(prg);raws.append(prg.read_bytes());files.extend((asm,prg,Path(str(prg)+'.labels'),log))
 def pc(ph,line):return labs[ph][f'zeropage_bisim_line_{line}']
 def byte(ph,addr):return raws[ph][addr-int.from_bytes(raws[ph][:2],'little')+2]
 pairs=[]
 for old,new in edit['mapping'].items():
  p=instruction(edit['old'][old])
  if not p:continue
  a,b=pc(0,old),pc(1,new);x,y=byte(0,a),byte(1,b);assert x==y and OPS[x][0]==p[0]
  target_line=-1
  if p[0]in BRANCH|{'jmp','jsr'}:
   found=[i for i,line in enumerate(edit['old'])if line.strip()==p[1]+':']
   if len(found)==1:target_line=found[0]
  pairs.append((a,b,x,OPS[x][1],old,target_line))
 erased=[]
 for p in edit['plans']:erased.append((pc(0,p['call']),pc(0,p['entry']),pc(0,p['ret']),pc(0,p['call'])+3,pc(1,p['new_begin']),pc(1,p['new_end']),p['entry']))
 # A source publication is checked at its actual old instruction boundary.
 # The exact raw-line map places the matching new event in that same stage,
 # including at synthetic entry/return anchors of an erased physical call.
 cells={r['label']:r for r in catalog['cells']};runtime_published={m[1]for line in edit['old']if line.strip().startswith('; zeropage_private_')and(m:=re.search(r'\blabel=(\w+)',line))};typed=[r for r in catalog['cells']if r['width']in(1,2)and(r['label']in runtime_published or any(r['label']in lab for lab in labs))];unmaterialized=[r for r in catalog['cells']if r['width']in(1,2)and r not in typed];cell_index={r['label']:i for i,r in enumerate(typed)};published=set();events=[];next_instruction={};next_i=None
 for i in range(len(edit['old'])-1,-1,-1):
  if instruction(edit['old'][i]):next_i=i
  next_instruction[i]=next_i
 for i,line in enumerate(edit['old']):
  if not line.strip().startswith('; zeropage_private_'):continue
  m=re.fullmatch(r'\s*; zeropage_private_(?:local|parameter)_store (.*)',line);assert m,('unsupported source event',line)
  fields=dict(t.split('=')for t in m[1].split());label=fields['label'];cell=cells[label];assert cell['owner']==fields['owner']and cell['binding']==fields['binding']and cell['width']in(1,2);b=int(fields['byte']);assert 0<=b<cell['width']and i in edit['mapping'];new_line=edit['mapping'][i];assert edit['new'][new_line].strip()==line.strip();anchor=next_instruction[i];assert anchor is not None
  kind=0;eid=0
  for k,p in enumerate(edit['plans']):
   if anchor==p['call']:kind=1;eid=k
   elif anchor==p['ret']:kind=2;eid=k
  new_pc=pc(1,edit['mapping'][anchor])if kind==0 else erased[eid][4 if kind==1 else 5]
  published.add(label);events.append((pc(0,anchor),new_pc,'axy'.index(fields['register']),'axy'.index(fields['register']),i,kind,eid,cell_index[label],b))
 spans=[]
 def data(m):return[s for s in m['sections']if s['kind']in('static_frame','scratch','data','rodata','bss','return_slot')and s['size']]
 for a,b in zip(data(maps[0]),data(maps[1]),strict=True):
  assert(a['kind'],a['owner'],a['size'],a['labels'])==(b['kind'],b['owner'],b['size'],b['labels']);spans.append((a['start'],b['start'],a['size'],int(a['kind']in('static_frame','scratch','bss','return_slot'))))
 # Independently restrict every moved memory operand to a fixed owned byte.
 direct={0xa5,0xad,0xa6,0xae,0xa4,0xac,0x85,0x8d,0x86,0x8e,0x84,0x8c,0x65,0x6d,0xe5,0xed,0x25,0x2d,0x05,0x0d,0x45,0x4d,0xc5,0xcd,0xe4,0xec,0xc4,0xcc,0x24,0x2c,0xe6,0xee,0xc6,0xce,0x06,0x0e,0x46,0x4e,0x26,0x2e,0x66,0x6e}
 immediate={0xa9,0xa2,0xa0,0x69,0xe9,0x29,0x09,0x49,0xc9,0xe0,0xc0}
 # ZP admission itself remains an unchanged typed planner fact; direct old/new
 # operands must still refer to the same unchanged claim/alias and avoid ports.
 for plan in edit['plans']:
  for line in range(plan['body_first'],plan['body_end']):
   inst=instruction(edit['old'][line])
   if not inst:continue
   addr=pc(0,line);opcode=byte(0,addr)
   if inst[0]in BRANCH|{'jmp'}:continue
   if opcode in direct:
    width=OPS[opcode][1];address=byte(0,addr+1)|(byte(0,addr+2)<<8 if width==3 else 0)
    assert not 0x100<=address<0x200 and address>=2
    assert address<0x100 or any(start<=address<start+size for start,_,size,_ in spans),('unowned moved read/write',inst,address)
   else:assert opcode in immediate or OPS[opcode][1]==1,('unsupported moved addressing mode',inst,opcode)
 assert maps[0].get('zero_page')==maps[1].get('zero_page')
 # Source-cell widths/binding identities stay unchanged, even for virtual words.
 typed=[dict(label=r['label'],width=r['width'],owner=r['owner'],binding=r['binding'],addresses=[lab.get(r['label'],0)for lab in labs],virtual=r['label']in published)for r in typed]
 for r in typed:assert bool(r['addresses'][0])==bool(r['addresses'][1])and(r['virtual']or all(r['addresses']))
 result=dict(name=name,source=str(source),images=list(map(str,images)),pairs=pairs,erased=erased,events=events,spans=spans,typed_cells=typed,unmaterialized_cells=unmaterialized,entry=[labs[ph][entry]for ph in range(2)],plans=edit['plans'],actual_instruction_anchors=True,source_publications_preserved=True)
 report=out/(name+'-certificate.json');report.write_text(json.dumps(result,indent=2)+'\n');files.append(report);return result,files
