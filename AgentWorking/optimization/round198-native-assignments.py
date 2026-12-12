"""Independently bind real/virtual assignments to emitter locals and typed source frames."""
import difflib,json,os,re,subprocess
from pathlib import Path
from allocation import audit as audit_allocation
from parameter_proof import PARAM,ELIDED_PARAM,audit as audit_parameters,has_parameters
from parameter_inventory import record_parameters
from entry_audit import bind as bind_entries
from observer_inventory import record_observers
from shift_audit import audit as audit_shift
STATIC=re.compile(r'^\s*; zeropage_private_local_store owner=(\w+) binding=(\w+) label=(\w+) byte=([01]) register=([axy])$')
ARENA=re.compile(r'^\s*; zeropage_private_arena_store owner=(\w+) binding=(\w+) offset=(\d+) width=([12]) fp=(\d+) byte=([01]) register=([axy])$')
ELIDED=re.compile(r'^\s*; zeropage_elided_static_local owner=(\w+) binding=(\w+) label=(\w+) width=([12])$')
STORE=re.compile(r'^(sta|stx|sty) (?:@w )?([\w$]+)([+-](?:\$[0-9a-fA-F]+|\d+))?$')
INSTRUCTION=re.compile(r'^[a-z]{3}(?:\s|$)')
def symbols(p):
 return {m[2]:int(m[1],16) for line in Path(str(p)+'.labels').read_text().splitlines() if(m:=re.fullmatch(r'al ([0-9a-fA-F]+) \.(.+)',line))}
def number(s):return int(s[1:],16) if s.startswith('$') else int(s)
def prepare(name,images,lab,metadata,maps,folder,frames,source=None):
 assert metadata[0]['static_cells']==metadata[1]['static_cells']
 roots={r['label']:r for r in metadata[0]['static_cells']};assert len(roots)==len(metadata[0]['static_cells'])
 texts=[Path(str(p)+'.asm').read_text() for p in images];elided=[];parameter_files=[];catalog=None
 shift=audit_shift(*texts)
 if has_parameters(texts)or shift['entry_plans']or shift['constant_plans']['changed']:
  assert source is not None;catalog,parameter_files=record_parameters(source,folder/(name+'-parameters.json'))
 parameters=audit_parameters(texts,lab,maps,catalog);roots.update(parameters['roots'])
 observers=None
 if(shift['entry_plans']or shift['constant_plans']['changed'])and not catalog['image_unobserved']:
  observers,extra=record_observers(source,images,folder/(name+'-observers.json'));parameter_files+=extra
 entries=bind_entries(texts,lab,maps,catalog,observers)
 from readonly_alias import bind as bind_aliases
 aliases=bind_aliases(texts,lab,maps,catalog)
 for ph,text in enumerate(texts):
  records={}
  for line in text.splitlines():
   if(m:=ELIDED.fullmatch(line) or ELIDED_PARAM.fullmatch(line)):
    owner,binding,label,width=m.groups();root=roots[label];assert(root['owner'],root['binding'],root['width'])==(owner,binding,int(width)) and label not in lab[ph] and label not in records
    assert not any(label in sec['labels'] for sec in maps[ph]['sections']);records[label]=int(width)
  elided.append(records)
 allocation_proof=audit_allocation(texts,lab,maps,parameters)
 cells=[];indices={};phase_marks=[[],[]];files=[Path(__file__),Path(__file__).with_name('constant_audit.py'),Path(__file__).with_name('reload_audit.py'),Path(__file__).with_name('dead_audit.py'),Path(__file__).with_name('readonly_alias.py'),Path(__file__).with_name('allocation.py'),Path(__file__).with_name('shift_audit.py'),Path(__file__).with_name('parameter_proof.py'),Path(__file__).with_name('entry_audit.py'),Path(__file__).with_name('source_liveness.py'),Path(__file__).with_name('path_values.py'),Path(__file__).with_name('arena_addresses.py'),Path(__file__).with_name('arena_values.py'),Path(__file__).with_name('legacy_shift_audit.py'),Path(__file__).with_name('observer_inventory.py'),*parameter_files]
 for phase,text in enumerate(texts):
  for order,line in enumerate(text.splitlines()):
   sm,am=STATIC.fullmatch(line),ARENA.fullmatch(line)
   pm=PARAM.fullmatch(line)
   if not(sm or am or pm):continue
   if pm:
    caller,owner,binding,label,byte,reg=pm.groups();sm=(owner,binding,label,byte,reg)
   if sm:
    owner,binding,label,byte,reg=sm if pm else sm.groups();root=roots[label]
    assert(root['owner'],root['binding'])==(owner,binding) and int(byte)<root['width'] and root['width'] in(1,2)
    key=(0,owner,binding);addresses=[l.get(label,0) for l in lab];allocated=[label in l for l in lab];width=root['width'];fi=si=offset=fp=0
    for ph,addr in enumerate(addresses):
     if not allocated[ph]:assert elided[ph].get(label)==width;continue
     assert label not in elided[ph]
     sections=[s for s in maps[ph]['sections'] if s['owner']=='function:'+owner and s['kind']=='static_frame' and s['start'] is not None and s['start']<=addr and addr+width<=s['end']]
     assert len(sections)==1 and label in sections[0]['labels']
     assert not [alias for alias in sections[0]['labels'] if alias!=label and alias in lab[ph] and addr<=lab[ph][alias]<addr+width]
   else:
    owner,binding,offset,width,fp,byte,reg=am.groups();offset,width,fp=map(int,(offset,width,fp));key=(1,owner,binding);label=owner+'.'+binding;addresses=[fp+offset]*2;allocated=[True,True]
    fi=next(i for i,f in enumerate(frames) if f[0]==owner);si=next(i for i,s in enumerate(frames[fi][-1]) if s[0]==binding)
    for data in metadata:
     f=next(f for f in data['frames'] if f['name']==owner);slot=next(s for s in f['slots'] if s['name']==binding)
     assert slot['kind']=='local' and (slot['type_kind'] in('bool','u8','i8','u16','i16','usize') or slot['enum_scalar'])
     assert(slot['offset'],slot['size'])==(offset,width) and offset+width<=f['size']
     assert data['stack_base']<=fp and fp+f['size']<=data['stack_base']+data['stack_capacity']
     assert int(byte)<width
   description=dict(source_origin='parameter' if pm else 'local',kind=key[0],name=label,owner=owner,binding=binding,old=addresses[0],new=addresses[1],size=width,fi=fi,si=si,offset=offset,fp=fp,allocated=allocated)
   if key not in indices:indices[key]=len(cells);cells.append(dict(description,virtual=[False,False]))
   ci=indices[key];assert all(cells[ci][k]==v for k,v in description.items());cells[ci]['virtual'][phase]=True
   phase_marks[phase].append((order,ci,int(byte),'axy'.index(reg)))
 cell_maps=[]
 for phase in(0,1):
  addresses={c['old' if phase==0 else 'new']+b:(i,b) for i,c in enumerate(cells) if c['allocated'][phase] for b in range(c['size'])}
  assert len(addresses)==sum(c['size'] for c in cells if c['allocated'][phase]);cell_maps.append(addresses)
 for phase in(0,1):assert set(elided[phase])=={c['name'] for c in cells if not c['kind'] and not c['allocated'][phase]}
 # Replace actual old stores and both generations' virtual markers by identical
 # source assignments. Every other emitted instruction must remain identical.
 streams=[]
 for phase,text in enumerate(texts):
  virtual={order:(ci,byte,reg) for order,ci,byte,reg in phase_marks[phase]};stream=[]
  for order,raw in enumerate(text.splitlines()):
   if phase==0 and order in shift['removed_old_lines']:continue
   if order in virtual:stream.append(('assign',*virtual[order]));continue
   if phase==1 and order in shift['expansions']:
    stream.extend(('instruction',op) for op in shift['expansions'][order]);continue
   line=raw.strip();m=STORE.fullmatch(line);address=None
   if m:
    base=lab[phase].get(m[2]);base=number(m[2]) if base is None and(m[2].startswith('$') or m[2].isdigit()) else base
    if base is not None:
     off=m[3] or '+0';address=base+(-1 if off.startswith('-') else 1)*number(off.lstrip('+-'))
   if address in cell_maps[phase]:
    ci,byte=cell_maps[phase][address];assert not cells[ci]['virtual'][phase],(name,'retained store to virtual cell',ci)
    stream.append(('assign',ci,byte,{'sta':0,'stx':1,'sty':2}[m[1]]))
   elif INSTRUCTION.match(line):stream.append(('instruction',line))
  streams.append(stream)
 if streams[0]!=streams[1]:
  path=folder/(name+'-instruction-difference.txt');path.write_text(''.join(difflib.unified_diff([str(l)+'\n' for l in streams[0]],[str(l)+'\n' for l in streams[1]])));raise AssertionError((name,'non-store instruction difference',path))
 from dead_audit import bind as bind_reloads
 reloads=bind_reloads(texts,lab,maps,catalog,observers)['reloads']
 markers=[];controls=[];reads=[];register_reads=[];real_call_bindings=[]
 for phase,text in enumerate(texts):
  source_labels={m[1]:i for i,l in enumerate(text.splitlines()) if(m:=re.fullmatch(r'(\w+):',l.strip()))};virtual={o:(ci,b,r) for o,ci,b,r in phase_marks[phase]};annotated=[];points=[];edges=[]
  real_points={site['line']:site for site in parameters['real_sites']if site['phase']==phase}
  register_aliases={(rr['old_line'],rr['new_line'],rr['byte']):r['label']for r in aliases['aliases']for rr in r.get('register_reads',[])}
  alias_points={point[phase]: (r['label'],point[2]) for r in aliases['aliases'] for point in r['reads']if not(phase==1 and point in register_aliases)}
  register_points={r['new_line']for r in reloads}if phase==1 else set()
  for order,raw in enumerate(text.splitlines(keepends=True)):
   if order in register_points:annotated.append(f'zeropage_r197_register_{order}:\n')
   if order in real_points:annotated.append(f'zeropage_r191_call_{order}:\n')
   if order in alias_points:annotated.append(f'zeropage_r188_read_{order}:\n')
   if order in virtual:
    label=f'zeropage_r179_virtual_{len(points)}';assert label not in lab[phase];annotated.append(label+':\n');points.append((label,*virtual[order],order))
   if(m:=re.fullmatch(r'\s*(?:jmp|jsr|bcc|bcs|beq|bne|bmi|bpl|bvc|bvs) (\w+)\s*',raw)):
    label=f'zeropage_r179_control_{len(edges)}';assert label not in lab[phase];annotated.append(label+':\n');edges.append((label,m[1],source_labels[m[1]]))
   annotated.append(raw)
  asm=folder/(name+f'-{phase}-annotated.asm');asm.write_text(''.join(annotated));prg=asm.with_suffix('.prg');log=asm.with_suffix('.log')
  tass=os.environ.get('ZEROPAGE_64TASS') or str(Path('../zeropage-tooling/bin/64tass').resolve());r=subprocess.run([tass,'--m65xx','--cbm-prg','--vice-labels','-l',str(prg)+'.labels','-o',str(prg),str(asm)],capture_output=True,text=True);log.write_text(r.stdout+r.stderr);assert r.returncode==0,r.stderr
  assert prg.read_bytes()==Path(images[phase]).read_bytes(),(name,'annotation changed executable');labels=symbols(prg)
  raw_image=prg.read_bytes();load=int.from_bytes(raw_image[:2],'little')
  for order,site in real_points.items():
   pc=labels[f'zeropage_r191_call_{order}'];offset=pc-load+2;instruction=raw_image[offset:offset+3]
   assert len(instruction)==3 and instruction[0]==0x20 and int.from_bytes(instruction[1:],'little')==lab[phase][site['owner']]
   assert labels[site['owner']]==lab[phase][site['owner']]
   real_call_bindings.append(dict(**site,pc=pc,opcode=instruction[0],operand=lab[phase][site['owner']],byte_identical_annotation=True))
  for order,(formal,byte) in alias_points.items():
   ci=next(i for i,c in enumerate(cells)if c['name']==formal)
   alias=next(r for r in aliases['aliases']if r['label']==formal)
   address=lab[phase][formal if phase==0 and not alias['existing'] else alias['actual']]+byte
   reads.append((phase,labels[f'zeropage_r188_read_{order}'],ci,byte,address))
  if phase==1:
   for r in reloads:
    key=(r['old_line'],r['new_line'],0 if not r['arg'].endswith('+1')else 1)
    formal=register_aliases.get(key);ci=next(i for i,c in enumerate(cells)if c['name']==formal)if formal else-1
    register_reads.append((labels[f"zeropage_r197_register_{r['new_line']}"],r['addresses'][1],r['register'],ci,key[2]if formal else 0))
  markers.extend((phase,labels[label],ci,b,reg,order) for label,ci,b,reg,order in points)
  controls.extend((phase,labels[label],lab[phase][target],order) for label,target,order in edges)
  files.extend((asm,prg,Path(str(prg)+'.labels'),log))
 calls=sorted(set(re.findall(r'^\s*jsr (\w+)\s*$',texts[0],re.M))|set(re.findall(r'^\s*jsr (\w+)\s*$',texts[1],re.M)));targets=[(lab[0][target],lab[1][target],target) for target in calls]
 manifest=folder/(name+'-assignments.json');manifest.write_text(json.dumps(dict(cells=cells,markers=markers,controls=controls,calls=targets,reads=reads,register_reads=register_reads,readonly_aliases=aliases['proof'],annotation_bytes_equal=True,only_selected_stores_removed=True,only_certified_edits=True,allocation_proof=allocation_proof,parameter_certificate=parameters['proof'],real_parameter_calls=real_call_bindings,entry_certificate=entries),indent=2)+'\n');files.append(manifest)
 return dict(cells=cells,markers=markers,controls=controls,calls=targets,reads=reads,register_reads=register_reads,files=files)
