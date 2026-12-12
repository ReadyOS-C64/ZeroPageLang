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
 elided=[records(t) for t in texts];assert not elided[0], 'R173 before compiler has no reclaimed locals'
 removed=elided[1];old=texts[0].splitlines();drop=set();total=0
 for label,r in removed.items():
  assert label in labels[0] and label not in labels[1];address=labels[0][label];width=r['width'];assert 0x200<=address and address+width<=0xa000
  sections=[s for s in maps[0]['sections'] if s['owner']=='function:'+r['owner'] and s['kind']=='static_frame' and label in s['labels'] and s['start']<=address and address+width<=s['end']];assert len(sections)==1
  assert not any(label in s['labels'] for s in maps[1]['sections'])
  peer=[labels[0][name] for name in sections[0]['labels'] if name!=label and labels[0][name]>=address]
  assert not any(v==address for v in peer) and min([sections[0]['end'],*peer])==address+width
  sites=[i for i,l in enumerate(old) if l.strip()==label+':'];assert len(sites)==1;i=sites[0];drop.add(i);i+=1
  while i<len(old) and(not old[i].strip() or old[i].lstrip().startswith(';')):i+=1
  assert old[i].strip()==('.byte 0' if width==1 else '.word 0');drop.add(i);total+=width
 def structural(lines,dropped):return [l.strip() for i,l in enumerate(lines) if i not in dropped and l.strip() and not l.lstrip().startswith(';') and not INSTRUCTION.match(l.strip())]
 assert structural(old,drop)==structural(texts[1].splitlines(),set()),'retained non-instruction layout changed'
 before=[s for s in maps[0]['sections'] if s['kind']!='code'];after=[s for s in maps[1]['sections'] if s['kind']!='code']
 for a,b in zip(before,after,strict=True):
  assert(a['owner'],a['kind'])==(b['owner'],b['kind']);gone={name:r for name,r in removed.items() if a['owner']=='function:'+r['owner'] and a['kind']=='static_frame'}
  assert a['size']-b['size']==sum(r['width'] for r in gone.values()) and b['labels']==[name for name in a['labels'] if name not in gone]
  for name in b['labels']:
   address=labels[0][name];shift=sum(r['width'] for label,r in gone.items() if labels[0][label]+r['width']<=address)
   assert labels[1][name]==b['start']+address-a['start']-shift
 return dict(reclaimed_cells=len(removed),reclaimed_bytes=total,only_exact_scalar_declarations_removed=True,retained_data_geometry_verified=True)
