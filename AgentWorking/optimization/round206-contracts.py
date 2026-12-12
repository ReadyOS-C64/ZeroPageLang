"""Typed reclamation and complete physical data section contracts."""
import json,re,sys
from pathlib import Path
sys.path.insert(0,'scripts');from optimization_report import digest
sys.path.insert(0,'build/opt-after/round200/bisim');from audit import labels
w=Path('build/opt-after/round206');certs=[json.loads(p.read_text())for p in(w/'proof').glob('*/certificate.json')]
def verify(a,b):
 images=list(map(Path,(a,b)));raw=[p.read_bytes()for p in images];texts=[Path(str(p)+'.asm').read_text()for p in images];maps=[json.loads(Path(str(p)+'.zpmap.json').read_text())for p in images];labs=[labels(p)for p in images]
 if raw[0]==raw[1]:
  assert texts[0]==texts[1]and Path(str(images[0])+'.labels').read_bytes()==Path(str(images[1])+'.labels').read_bytes()
  for m in maps:m['prg'].pop('path')
  assert maps[0]==maps[1];return dict(exact=True,allocated_bytes_reclaimed=0)
 found=[c for c in certs if [digest(p)for p in c['images']]==[digest(p)for p in images]];assert len(found)==1;cert=found[0];fresh=cert['edit']['fresh'];widths=sum(r['width']for r in fresh.values());assert len(raw[0])-len(raw[1])==4*widths
 for ph in(0,1):assert texts[ph]==Path(cert['images'][ph]+'.asm').read_text()
 for k in('image','memory_regions','memory_placements'):assert maps[0].get(k)==maps[1].get(k)
 claims=[re.findall(r'(?m)^; zeropage_(?:zero_page|zp_|stack|software_stack)[^\n]*|^(?:zeropage_stack_(?:sp|fp)|zeropage_zp_\w+) = [^\n]*',t)for t in texts];assert claims[0]==claims[1];total=0
 for x,y in zip(maps[0]['sections'],maps[1]['sections'],strict=True):
  assert(x['kind'],x['owner'])==(y['kind'],y['owner'])
  if x['kind']=='code':continue
  removed=sorted((labs[0][n],fresh[n]['width'])for n in fresh if n in x['labels']);assert y['size']==x['size']-sum(width for address,width in removed)and y['labels']==[n for n in x['labels']if n not in fresh]
  for n in y['labels']:assert labs[1][n]-y['start']==labs[0][n]-x['start']-sum(width for address,width in removed if address<labs[0][n])
  if not x['size']:continue
  origins=[int.from_bytes(r[:2],'little')for r in raw];chunk=bytearray();cursor=x['start']
  for address,width in removed:assert cursor<=address and address+width<=x['end'];chunk+=raw[0][cursor-origins[0]+2:address-origins[0]+2];cursor=address+width
  chunk+=raw[0][cursor-origins[0]+2:x['end']-origins[0]+2];assert chunk==(raw[1][y['start']-origins[1]+2:y['end']-origins[1]+2]if y['size']else b'');total+=len(chunk)
 return dict(exact=False,allocated_bytes_reclaimed=widths,code_bytes_removed=3*widths,complete_declared_types_and_widths_retained=True,mapped_data_bytes=total,source_zp_stack_claims_unchanged=True)
if __name__=='__main__':
 before=json.loads((w/'corpus-before.json').read_text());after=json.loads((w/'corpus-after.json').read_text());rows={s:verify(a['artifact'],after[s]['artifact'])for s,a in before.items()};(w/'corpus-contracts.json').write_text(json.dumps(rows,indent=2)+'\n');print(len(rows),'corpus data/source contracts green')
