"""Typed closed-inline/unique-real-call publications and exact allocation proof."""
import re
PARAM=re.compile(r'^\s*; zeropage_private_parameter_store caller=(\w+) owner=(\w+) binding=(\w+) label=(\w+) byte=([01]) register=([axy])$')
ELIDED_PARAM=re.compile(r'^\s*; zeropage_elided_static_parameter owner=(\w+) binding=(\w+) label=(\w+) width=([12])$')
STORE=re.compile(r'^(sta|stx|sty) (?:@w )?([\w$]+)([+-](?:\$[0-9a-fA-F]+|\d+))?$')
def number(s):return int(s[1:],16)if s.startswith('$')else int(s)
def compiler_lines(text):
 user=False
 for i,line in enumerate(text.splitlines()):
  stripped=line.strip()
  if stripped.startswith('; inline asm'):user=True
  if stripped=='; end inline asm':user=False;continue
  if not user:yield i,line

def has_parameters(texts):return any(PARAM.fullmatch(line)or ELIDED_PARAM.fullmatch(line)for text in texts for _,line in compiler_lines(text))
def records(text):
 result={}
 for i,line in compiler_lines(text):
  if m:=ELIDED_PARAM.fullmatch(line):
   owner,binding,label,width=m.groups();assert label not in result;result[label]=dict(owner=owner,binding=binding,label=label,width=int(width),line=i)
 return result

def expand(text):
 lines=text.splitlines();active={i for i,_ in compiler_lines(text)};pending=None;result=[]
 for i,line in enumerate(lines):
  if i in active and(m:=PARAM.fullmatch(line)):
   caller,owner,binding,label,byte,reg=m.groups();result.append('    st'+reg+' '+label+('+'+byte if byte!='0'else''));continue
  if i in active and(m:=ELIDED_PARAM.fullmatch(line)):
   assert pending is None;pending=int(m[4]);result.append(m[3]+':');continue
  if pending is not None and line.strip()=='; zeropage_elided_static_allocation':result.append('    '+('.byte 0'if pending==1 else'.word 0'));pending=None;continue
  result.append(line)
 assert pending is None
 return '\n'.join(result)+ ('\n'if text.endswith('\n')else'')

def audit(texts,labs,maps,catalog):
 from readonly_alias import bind as bind_aliases
 alias_certificate=bind_aliases(texts,labs,maps,catalog)
 allowed=alias_certificate['allowed_reads']
 selected={}
 for text in texts:
  for _,line in compiler_lines(text):
   if m:=PARAM.fullmatch(line):
    caller,owner,binding,label,byte,reg=m.groups();description=(caller,owner,binding)
    assert label not in selected or selected[label]==description;selected[label]=description
 assert bool(selected)==has_parameters(texts)
 if not selected:return dict(roots={},elided=[{},{}],markers=[{},{}],removed=[],real_sites=[],proof=dict(parameters=0,removed_stores=0,reclaimed_bytes=0,real_call_parameters=0))
 assert catalog and catalog['closed_program'] and catalog['image_unobserved'] and catalog['stack_unobserved']
 functions={r['name']:r for r in catalog['functions']};decls={r['label']:r for r in catalog['parameters']};assert len(decls)==len(catalog['parameters'])
 roots={};elided=[records(t)for t in texts];markers=[{},{}];removed=[];physical_counts=[0,0];real_sites=[];real_labels=set()
 for label,(caller,owner,binding)in selected.items():
  root=decls[label];assert(root['owner'],root['binding'])==(owner,binding) and root['width']in(1,2)
  assert root['type_kind']in('bool','u8','i8','u16','i16','usize')or root['enum_scalar']
  assert functions[owner]['root_reason']is None and functions[owner]['policy']=='static' and functions[caller]['policy']=='static'
  roots[label]=dict(root,caller=caller)
  for ph,text in enumerate(texts):
   visible=dict(compiler_lines(text));code_owner=None;owners={};sites=[]
   references=[];entries=[];real_calls=[]
   for i,line in enumerate(text.splitlines()):
    stripped=line.strip()
    if i in visible:
     if m:=re.fullmatch(r'\s*; zeropage_section_begin owner=function:(\w+) kind=code(?: .*)?',line):code_owner=m[1]
     if stripped.startswith('; zeropage_section_end '):code_owner=None
     if stripped=='; zeropage_inline_begin function='+owner:sites.append((i,code_owner))
    owners[i]=code_owner
    if stripped and not stripped.startswith(';')and re.search(r'(?<![\w$])'+re.escape(owner)+r'(?![\w$])',line,re.I):
     assert i in visible,('user asm function reference',owner,line)
     references.append(i)
     if stripped==owner+':':entries.append((i,code_owner))
     elif re.fullmatch(r'jsr (?:@w )?'+re.escape(owner),stripped):real_calls.append((i,code_owner))
     else:raise AssertionError(('escaping function reference',owner,line))
   real=bool(entries or real_calls)
   if real:
    assert not sites and len(entries)==len(real_calls)==1 and len(references)==2
    assert entries[0][1]==owner and real_calls[0][1]==caller and owner!=caller and owner in labs[ph]
    assert root['width']==1 and all(f['policy']=='static'for f in functions.values())and catalog['stack']is None
    sites=real_calls;real_labels.add(label);real_sites.append(dict(phase=ph,line=real_calls[0][0],entry_line=entries[0][0],owner=owner,caller=caller,label=label))
   else:assert len(sites)==1 and sites[0][1]==caller and owner not in labs[ph]and not references
   site=sites[0][0];address=labs[ph].get(label);width=root['width'];virtual=[];physical=[]
   if address is None:
    assert label in elided[ph]and elided[ph][label]['width']==width
    assert not any(label in s['labels']for s in maps[ph]['sections'])
   else:
    assert label not in elided[ph];sections=[s for s in maps[ph]['sections']if s['kind']=='static_frame'and s['owner']=='function:'+owner and s['size']and s['start']<=address and address+width<=s['end']and label in s['labels']];assert len(sections)==1
    section=sections[0];assert 0x200<=section['start']<section['end']<=0xa000
    assert not [k for k in section['labels']if k!=label and address<=labs[ph][k]<address+width]
   for i,line in enumerate(text.splitlines()):
    if i in visible and(m:=PARAM.fullmatch(line))and m[4]==label:
     assert(m[1],m[2],m[3])==(caller,owner,binding)and i<site and owners[i]==caller
     byte=int(m[5]);assert byte<width and(not real or i+1==site);virtual.append(byte);markers[ph][i]=(owner,binding,label,byte,m[6]);continue
    stripped=line.strip()
    if not stripped or stripped.startswith(';')or stripped==label+':':continue
    sm=STORE.fullmatch(stripped);tokens=re.findall(r'[A-Za-z_][\w$]*',stripped)
    target=None
    parts=stripped.split(None,1)
    if len(parts)==2:
     ref=re.fullmatch(r'(?:@w )?([\w$]+)([+-](?:\$[0-9a-fA-F]+|\d+))?',parts[1])
     if ref:
      base=labs[ph].get(ref[1]);base=number(ref[1])if base is None and(ref[1].isdigit()or ref[1].startswith('$'))else base
      if base is not None:
       offset=ref[2]or'+0';target=base+(-1 if offset.startswith('-')else 1)*number(offset.lstrip('+-'))
    touches=address is not None and target is not None and address<=target<address+width
    if touches and i in allowed[ph]:continue
    if touches:
     assert sm and sm[2]==label and i in visible and i<site and owners[i]==caller,('read/alias/out-of-scope',label,line)
     assert not real or i+1==site,('nonadjacent real publication',label,line)
     physical.append(target-address)
    elif label in tokens:raise AssertionError(('escaped parameter',label,line))
   assert (sorted(virtual)==list(range(width))and not physical)or(sorted(physical)==list(range(width))and not virtual),(label,ph,virtual,physical)
   physical_counts[ph]+=len(physical)
  if label in labs[0]and label not in labs[1]:
   before=texts[0].splitlines();index=next(i for i,l in enumerate(before)if l.strip()==label+':');next_line=next(l.strip()for l in before[index+1:]if l.strip()and not l.lstrip().startswith(';'));assert next_line==('.byte 0'if root['width']==1 else'.word 0')
   section=next(s for s in maps[0]['sections']if label in s['labels']);next_address=min([labs[0][k]for k in section['labels']if labs[0][k]>labs[0][label]]+[section['end']]);assert next_address==labs[0][label]+root['width'];removed.append(dict(root,old=labs[0][label]))
 return dict(roots=roots,elided=elided,markers=markers,removed=removed,real_sites=real_sites,proof=dict(parameters=len(roots),real_call_parameters=len(real_labels),removed_stores=physical_counts[0]-physical_counts[1],reclaimed_bytes=sum(r['width']for r in removed),private_typed_complete_closed_arguments=True,all_noncoalesced_source_reads_and_aliases_absent=True,readonly_aliases=alias_certificate['proof']))
