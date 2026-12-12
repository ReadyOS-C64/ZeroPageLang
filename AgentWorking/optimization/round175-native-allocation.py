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
 return dict(reclaimed_cells=0,reclaimed_bytes=0,existing_elided_identities_unchanged=True,retained_data_geometry_verified=True,shift=shifted['proof'])
