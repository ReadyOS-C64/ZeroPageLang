"""Whole preserved storage/ZP/source policy plus exact certified instruction edits."""
import json,sys
from pathlib import Path
sys.path.insert(0,'scripts');from optimization_report import digest
sys.path.insert(0,'build/opt-after/round200/bisim');from audit import labels
w=Path('build/opt-after/round208');certs=[json.loads(Path(r['certificate']).read_text())for r in json.loads((w/'proof/source-proof.json').read_text())['rows']]
def verify(a,b):
 paths=list(map(Path,(a,b)));raw=[p.read_bytes()for p in paths];texts=[Path(str(p)+'.asm').read_text()for p in paths];maps=[json.loads(Path(str(p)+'.zpmap.json').read_text())for p in paths]
 if raw[0]==raw[1]:
  assert texts[0]==texts[1]and Path(str(paths[0])+'.labels').read_bytes()==Path(str(paths[1])+'.labels').read_bytes()
  for m in maps:m['prg'].pop('path')
  assert maps[0]==maps[1];return dict(exact=True,allocated_bytes_reclaimed=0)
 found=[c for c in certs if Path(c['images'][0]).resolve()==paths[0].resolve()and[digest(p)for p in c['images']]==[digest(p)for p in paths]];assert len(found)==1;cert=found[0];assert len(raw[0])-len(raw[1])==3*len(cert['groups'])
 for ph in(0,1):assert texts[ph]==Path(cert['images'][ph]+'.asm').read_text()
 for key in('image','memory_regions','memory_placements','zero_page'):assert maps[0].get(key)==maps[1].get(key)
 labs=[labels(p)for p in paths];mapped=0
 for x,y in zip(maps[0]['sections'],maps[1]['sections'],strict=True):
  assert(x['kind'],x['owner'],x['labels'])==(y['kind'],y['owner'],y['labels'])
  if x['kind']=='code':continue
  assert x['size']==y['size']
  for n in x['labels']:assert labs[0][n]-x['start']==labs[1][n]-y['start']
  if not x['size']:continue
  origins=[int.from_bytes(r[:2],'little')for r in raw];content=[r[s['start']-o+2:s['end']-o+2]for r,s,o in zip(raw,(x,y),origins,strict=True)];assert content[0]==content[1];mapped+=len(content[0])
 return dict(exact=False,allocated_bytes_reclaimed=0,code_bytes_removed=3*len(cert['groups']),typed_word_groups=len(cert['groups']),mapped_remaining_data_bytes=mapped,all_allocations_source_zp_stack_claims_unchanged=True)
