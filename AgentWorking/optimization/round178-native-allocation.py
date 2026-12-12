"""Independently prove exact canonical scalar data/label deletion, no other layout edit."""
import re
ELIDED=re.compile(r'^\s*; zeropage_elided_static_local owner=(\w+) binding=(\w+) label=(\w+) width=([12])$')
INSTRUCTION=re.compile(r'^[a-z]{3}(?:\s|$)')
def records(text):
 result={}
 for line in text.splitlines():
  if(m:=ELIDED.fullmatch(line)):
   owner,binding,label,width=m.groups();assert label not in result;result[label]=dict(owner=owner,binding=binding,width=int(width))
 return result
def audit(texts,labels,maps):
 from shift_audit import audit as shift_audit
 shifted=shift_audit(*texts);elided=[records(t) for t in texts];assert elided[0]==elided[1]
 for phase in(0,1):
  for label in elided[phase]:assert label not in labels[phase] and not any(label in s['labels'] for s in maps[phase]['sections'])
 before=[s for s in maps[0]['sections'] if s['kind']!='code'];after=[s for s in maps[1]['sections'] if s['kind']!='code']
 for a,b in zip(before,after,strict=True):
  assert [a[k] for k in('owner','kind','size','labels')]==[b[k] for k in('owner','kind','size','labels')]
  if a['size']:
   for label in a['labels']:assert labels[0][label]-a['start']==labels[1][label]-b['start']
 for reload in shifted['reloads']:
  address=labels[0][reload['operand']]+reload['offset']
  candidates=[section for section in maps[0]['sections'] if section['owner']=='compiler' and section['kind']=='scratch' and section['size'] and section['start']<=address<section['end']]
  assert len(candidates)==1
  section=candidates[0];assert section['start']>=0x200 and(section['end']<=0xa000 or 0xc000<=section['start']<section['end']<=0xd000)
  after_address=labels[1][reload['operand']]+reload['offset'];after_sections=[s for s in maps[1]['sections'] if s['owner']=='compiler' and s['kind']=='scratch' and s['size'] and s['start']<=after_address<s['end']]
  assert len(after_sections)==1 and after_sections[0]['labels']==section['labels'] and address-section['start']==after_address-after_sections[0]['start']
 return dict(reclaimed_cells=0,reclaimed_bytes=0,existing_elided_identities_unchanged=True,retained_data_geometry_verified=True,shift=shifted['proof'])
