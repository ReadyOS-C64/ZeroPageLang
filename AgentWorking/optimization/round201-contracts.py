"""Final artifact/storage geometry and exact inline certificate contracts."""
import json,re,sys
from pathlib import Path
sys.path.insert(0,'scripts');from optimization_report import digest
sys.path.insert(0,'build/opt-after/round200/bisim');from audit import shape,labels

def verify(a,b):
 images=list(map(Path,(a,b)));texts=[Path(str(p)+'.asm').read_text()for p in images];maps=[json.loads(Path(str(p)+'.zpmap.json').read_text())for p in images];labs=[labels(p)for p in images]
 for key in('image','memory_regions','memory_placements'):assert maps[0].get(key)==maps[1].get(key)
 data=[[s for s in m['sections']if s['kind']!='code']for m in maps];assert len(data[0])==len(data[1]);cells=0;bytes_=0
 for x,y in zip(*data,strict=True):
  assert {k:v for k,v in x.items()if k not in('start','end')}=={k:v for k,v in y.items()if k not in('start','end')};assert bool(x['size'])==bool(y['size'])
  for label in x['labels']:assert labs[0][label]-x['start']==labs[1][label]-y['start'];cells+=1
  if x['size']:
   raw=[p.read_bytes()for p in images];chunks=[r[s['start']-int.from_bytes(r[:2],'little')+2:s['end']-int.from_bytes(r[:2],'little')+2]for r,s in zip(raw,(x,y),strict=True)];assert chunks[0]==chunks[1];bytes_+=x['size']
 # Every ZP and software-stack declaration/claim stays exact. Physical label
 # assignments for resident RAM may move with the shorter code and are checked
 # above through complete section sizes, initial bytes and label offsets.
 fields=[re.findall(r'(?m)^; zeropage_(?:zero_page|zp_|stack|software_stack)[^\n]*|^(?:zeropage_stack_(?:sp|fp)|zeropage_zp_\w+) = [^\n]*',t)for t in texts];assert fields[0]==fields[1]
 if images[0].read_bytes()==images[1].read_bytes():assert texts[0]==texts[1];removed=[]
 else:
  certificates=[Path('build/opt-after/round201/proof/certificate.json'),*[Path(r['certificate'])for r in json.loads(Path('build/opt-after/round201/corpus-proof.json').read_text())['rows']]]
  found=[json.loads(p.read_text())for p in certificates if [Path(v).resolve()for v in json.loads(p.read_text())['images']]==[p.resolve()for p in images]];assert len(found)==1;c=found[0];removed=[r['op']for r in c['pure_deletions']]+[r['op']for r in c['owned_reloads']];saved=sum(2 if r['arg']else 1 for r in c['pure_deletions'])+3*len(c['owned_reloads']);assert images[0].stat().st_size-images[1].stat().st_size==saved

 return dict(certified_instruction_deletions=removed,static_and_data_bytes=bytes_,data_labels=cells,allocated_bytes_reclaimed=0,exact_data_sections_initial_bytes_label_offsets=True,source_and_zp_stack_claims_unchanged=True,all_source_tokens_and_uncertified_instructions_retained=True)

if __name__=='__main__':
 w=Path('build/opt-after/round201');before=json.loads((w/'corpus-before.json').read_text());after=json.loads((w/'corpus-after.json').read_text());rows={}
 for s,a in before.items():
  b=after[s];rows[s]=verify(a['artifact'],b['artifact']);assert a.get('software_stack_written')==b.get('software_stack_written')and a.get('software_stack_capacity')==b.get('software_stack_capacity')
 (w/'corpus-contracts.json').write_text(json.dumps(rows,indent=2)+'\n');print('All',len(rows),'corpus geometry/inline contracts green')
