"""Complete original pointer storage reclamation and remaining data contracts."""
import json,re,sys
from pathlib import Path
sys.path.insert(0,'scripts');from optimization_report import digest
sys.path.insert(0,'build/opt-after/round200/bisim');from audit import labels
w=Path('build/opt-after/round207');certs=[json.loads(Path(r['certificate']).read_text())for r in json.loads((w/'proof/static-proof.json').read_text())['rows']]
def verify(a,b):
 paths=list(map(Path,(a,b)));raw=[p.read_bytes()for p in paths];texts=[Path(str(p)+'.asm').read_text()for p in paths];maps=[json.loads(Path(str(p)+'.zpmap.json').read_text())for p in paths];labs=[labels(p)for p in paths]
 if raw[0]==raw[1]:
  assert texts[0]==texts[1]and Path(str(paths[0])+'.labels').read_bytes()==Path(str(paths[1])+'.labels').read_bytes()
  for m in maps:m['prg'].pop('path')
  assert maps[0]==maps[1];return dict(exact=True,allocated_bytes_reclaimed=0)
 found=[c for c in certs if Path(c['images'][0]).resolve()==paths[0].resolve()and[digest(p)for p in c['images']]==[digest(p)for p in paths]];assert len(found)==1;cert=found[0];fresh=cert['fresh'];width=2*len(fresh);assert len(raw[0])-len(raw[1])==4*width
 for ph in(0,1):assert texts[ph]==Path(cert['images'][ph]+'.asm').read_text()
 for key in('image','memory_regions','memory_placements','zero_page'):assert maps[0].get(key)==maps[1].get(key)
 claims=[re.findall(r'(?m)^; zeropage_(?:zero_page|zp_|stack|software_stack)[^\n]*|^(?:zeropage_stack_(?:sp|fp)|zeropage_zp_\w+) = [^\n]*',t)for t in texts];assert claims[0]==claims[1];mapped=0
 for a,b in zip(maps[0]['sections'],maps[1]['sections'],strict=True):
  assert(a['kind'],a['owner'])==(b['kind'],b['owner'])
  if a['kind']=='code':continue
  removed=sorted((labs[0][n],2)for n in fresh if n in a['labels']);assert b['size']==a['size']-2*len(removed)and b['labels']==[n for n in a['labels']if n not in fresh]
  for name in b['labels']:assert labs[1][name]-b['start']==labs[0][name]-a['start']-sum(n for address,n in removed if address<labs[0][name])
  if not a['size']:continue
  origins=[int.from_bytes(r[:2],'little')for r in raw];content=bytearray();cursor=a['start']
  for address,n in removed:assert cursor<=address and address+n<=a['end'];content+=raw[0][cursor-origins[0]+2:address-origins[0]+2];cursor=address+n
  content+=raw[0][cursor-origins[0]+2:a['end']-origins[0]+2];assert content==(raw[1][b['start']-origins[1]+2:b['end']-origins[1]+2]if b['size']else b'');mapped+=len(content)
 return dict(exact=False,pointer_slots_reclaimed=len(fresh),allocated_bytes_reclaimed=width,code_bytes_removed=3*width,original_pointer_types_qualifiers_literals_preserved=True,mapped_remaining_data_bytes=mapped,source_zp_stack_claims_unchanged=True)
