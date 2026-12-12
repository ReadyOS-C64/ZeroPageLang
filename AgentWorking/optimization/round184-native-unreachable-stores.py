"""Separate closed-main unreachable stores from reachable equal-byte stores."""
import copy,json,sys
from pathlib import Path
sys.path.insert(0,'scripts');from optimization_report import digest
from entry_audit import bind
from assignments import symbols
w=Path('build/opt-after/round184');n=w/'native';files=[Path(__file__),n/'entry_audit.py',n/'arena_addresses.py'];rows=[]
for zp in ('e0','f7'):
 for count in (0,1,255):
  name=f'overflow-20-{zp}-{count}';images=[n/(name+'-'+phase+'.prg')for phase in ('before','after')];texts=[Path(str(p)+'.asm').read_text()for p in images];labels=list(map(symbols,images));maps=[json.loads(Path(str(p)+'.zpmap.json').read_text())for p in images];catalog_path=n/(name+'-parameters.json');catalog=json.loads(catalog_path.read_text());proof=bind(texts,labels,maps,catalog)
  assert proof['pointer_stores']>0
  assert bool(proof['unreachable_stores'])==(count==0)
  assert all(f.get('unreachable_from_closed_main')or f['all_known_bytes_equal']for f in proof['store_proofs'])
  rejected=[]
  for root in ('foreign','public'):
   bad=copy.deepcopy(catalog)
   if root=='foreign':next(f for f in bad['functions']if f['name']=='workload_update')['root_reason']='module_export'
   else:bad['closed_program']=False
   try:bind(texts,labels,maps,bad)
   except AssertionError:rejected.append(root)
   else:raise AssertionError(('unreachable certificate escaped private root',name,root))
  rows.append(dict(name=name,proof=proof,rejected_roots=rejected));files.extend([catalog_path,*[Path(str(p)+s)for p in images for s in ('','.asm','.labels','.zpmap.json')]])
p=n/'unreachable-stores';p.mkdir(exist_ok=True)
(p/'proof.json').write_text(json.dumps(dict(status='green',paired_programs=len(rows),negative_cases=2*len(rows),rows=rows,method='Exact-fit C8FD programs at zero/one/255 counts in both ZP bindings. Only fixed zero-iteration main makes any removed helper stores unreachable. Nonzero runs require actual known byte equality. All source catalogs reject both public and foreign roots. Independent closed-main worklist requires no address/store observation at each unreachable raw instruction; unknown byte equality is never inferred.',sha256={str(f):digest(f)for f in files}),indent=2)+'\n')
print(len(rows),'closed-main reachability programs and',2*len(rows),'public/foreign root rejections passed')
