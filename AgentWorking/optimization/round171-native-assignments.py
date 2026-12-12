"""Independently validate and instrument only certified removed static assignments."""
import collections,difflib,json,os,re,subprocess
from pathlib import Path
MARKER=re.compile(r'^\s*; zeropage_private_local_store owner=(\w+) binding=(\w+) label=(\w+) byte=([01]) register=([axy])$')
STORE=re.compile(r'^(sta|stx|sty) (?:@w )?(\w+)([+-](?:\$[0-9a-fA-F]+|\d+))?$')
INSTRUCTION=re.compile(r'^[a-z]{3}(?:\s|$)')
def symbols(p):
 return{m[2]:int(m[1],16)for line in Path(str(p)+'.labels').read_text().splitlines()if(m:=re.fullmatch(r'al ([0-9a-fA-F]+) \.(.+)',line))}
def prepare(name,images,lab,metadata,maps,folder):
 assert metadata[0]['static_cells']==metadata[1]['static_cells']
 roots={r['label']:r for r in metadata[0]['static_cells']};assert len(roots)==len(metadata[0]['static_cells'])
 texts=[Path(str(p)+'.asm').read_text()for p in images];marks=[m.groups()for l in texts[1].splitlines()if(m:=MARKER.fullmatch(l))]
 assert not any(MARKER.fullmatch(l)for l in texts[0].splitlines())
 cells=[];indices={};marked=[];files=[Path(__file__)]
 for owner,binding,label,byte,reg in marks:
  root=roots[label];assert(root['owner'],root['binding'])==(owner,binding)and int(byte)<root['width']
  if label not in indices:
   index=len(cells);indices[label]=index;addresses=[l[label]for l in lab]
   assert root['width']in(1,2)
   for addr,source_map in zip(addresses,maps,strict=True):
    sections=[s for s in source_map['sections']if s['owner']=='function:'+owner and s['kind']=='static_frame'and s['start']is not None and s['start']<=addr and addr+root['width']<=s['end']]
    assert len(sections)==1 and label in sections[0]['labels']
   for phase,addr in enumerate(addresses):
    peers=[alias for section in maps[phase]['sections']if section['owner']=='function:'+owner and section['kind']=='static_frame'for alias in section['labels']if alias!=label and alias in lab[phase] and addr<=lab[phase][alias]<addr+root['width']]
    assert not peers,(name,label,peers)
   cells.append(dict(name=label,owner=owner,binding=binding,old=addresses[0],new=addresses[1],size=root['width']))
  marked.append((indices[label],int(byte),'axy'.index(reg)))
 old_cells={c['old']+b:(i,b)for i,c in enumerate(cells)for b in range(c['size'])};assert len(old_cells)==sum(c['size']for c in cells)
 removed=[];retained=[]
 for raw in texts[0].splitlines():
  line=raw.strip();m=STORE.fullmatch(line)
  if m and m[2]in lab[0]:
   offset=m[3]or'0';sign=-1 if offset.startswith('-')else 1;number=offset.lstrip('+-');address=lab[0][m[2]]+sign*int(number[1:]if number.startswith('$')else number,16 if number.startswith('$')else 10)
   if address in old_cells:
    index,byte=old_cells[address];removed.append((index,byte,{'sta':0,'stx':1,'sty':2}[m[1]]));continue
  if INSTRUCTION.match(line):retained.append(line)
 actual=[l.strip()for l in texts[1].splitlines()if INSTRUCTION.match(l.strip())]
 assert removed==marked,(name,'assignment ordering',removed,marked)
 if retained!=actual:
  path=folder/(name+'-instruction-difference.txt');path.write_text(''.join(difflib.unified_diff([l+'\n'for l in retained],[l+'\n'for l in actual])));raise AssertionError((name,'non-store instruction difference',path))
 markers=[];controls=[]
 if marks:
  annotated=[];i=0;control_rows=[];marker_orders=[]
  source_labels={m[1]:index for index,line in enumerate(texts[1].splitlines())if(m:=re.fullmatch(r'(\w+):',line.strip()))}
  for order,raw in enumerate(texts[1].splitlines(keepends=True)):
   if MARKER.fullmatch(raw.rstrip('\r\n')):
    label=f'zeropage_r171_virtual_{i}';assert label not in lab[1];annotated.append(label+':\n');marker_orders.append(order);i+=1
   if(m:=re.fullmatch(r'\s*(?:jmp|jsr|bcc|bcs|beq|bne|bmi|bpl|bvc|bvs) (\w+)\s*',raw)):
    label=f'zeropage_r171_control_{len(control_rows)}';assert label not in lab[1];annotated.append(label+':\n');control_rows.append((label,m[1],source_labels[m[1]]))
   annotated.append(raw)
  asm=folder/(name+'-annotated.asm');asm.write_text(''.join(annotated));prg=folder/(name+'-annotated.prg');log=folder/(name+'-annotated.log')
  tass=os.environ.get('ZEROPAGE_64TASS')or str(Path('../zeropage-tooling/bin/64tass').resolve());r=subprocess.run([tass,'--m65xx','--cbm-prg','--vice-labels','-l',str(prg)+'.labels','-o',str(prg),str(asm)],capture_output=True,text=True);log.write_text(r.stdout+r.stderr);assert r.returncode==0,r.stderr
  assert prg.read_bytes()==Path(images[1]).read_bytes(),(name,'annotation changed executable')
  labels=symbols(prg)
  for i,(cell,byte,reg)in enumerate(marked):markers.append((labels[f'zeropage_r171_virtual_{i}'],cell,byte,reg,marker_orders[i]))
  controls=[(labels[label],lab[1][target],order)for label,target,order in control_rows]
  files.extend((asm,prg,Path(str(prg)+'.labels'),log))
 calls=sorted(set(re.findall(r'^\s*jsr (\w+)\s*$',texts[0],re.M))|set(re.findall(r'^\s*jsr (\w+)\s*$',texts[1],re.M)))
 targets=[(lab[0][target],lab[1][target],target)for target in calls]
 manifest=folder/(name+'-assignments.json');manifest.write_text(json.dumps(dict(cells=cells,markers=markers,controls=controls,calls=targets,annotation_bytes_equal=True,only_selected_stores_removed=True),indent=2)+'\n');files.append(manifest)
 return dict(cells=cells,markers=markers,controls=controls,calls=targets,files=files)
