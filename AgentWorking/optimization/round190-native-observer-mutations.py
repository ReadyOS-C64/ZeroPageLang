"""Keep exact actual-image observer evidence mandatory and bounded."""
import copy,hashlib,json,sys
from pathlib import Path
sys.path.insert(0,'scripts');from optimization_report import digest
from entry_audit import bind
from assignments import symbols
w=Path('build/opt-after/round190');n=w/'native';source='tests/fixtures/emu/lang/pass/parity/unit_lowering/optimization_direct_operands.zp64'
snapshots=[w/'corpus-before.json',w/'corpus-after.json'];images=[Path(json.loads(p.read_text())[source]['artifact'])for p in snapshots]
stem=hashlib.sha256(source.encode()).hexdigest()[:16];cat_path=w/'corpus-parameters'/(stem+'.json');obs_path=w/'corpus-parameters'/(stem+'-observers.json');cat=json.loads(cat_path.read_text());obs=json.loads(obs_path.read_text())
assert not cat['image_unobserved']and obs['actual_images_unobserved']and cat['stack_unobserved']
texts=[Path(str(p)+'.asm').read_text()for p in images];labs=[symbols(p)for p in images];maps=[json.loads(Path(str(p)+'.zpmap.json').read_text())for p in images];assert bind(texts,labs,maps,cat,obs)['removed_loads']>0
rows=[]
for name in('wrong-extent','observed-image','observed-stack'):
 bad=copy.deepcopy(obs)
 if name=='wrong-extent':bad['ranges'][0]['start']+=1
 elif name=='observed-image':bad['actual_images_unobserved']=False
 else:bad['stack_unobserved']=False
 try:bind(texts,labs,maps,cat,bad)
 except AssertionError:rows.append(dict(mutation=name,detected=True))
 else:raise AssertionError(('accepted false image evidence',name))
out=n/'observer-mutations';out.mkdir(exist_ok=True);files=[Path(__file__),n/'entry_audit.py',n/'observer_inventory.py',cat_path,obs_path,Path(source),*snapshots,*[Path(str(p)+s)for p in images for s in('','.asm','.labels','.zpmap.json')]]
(out/'proof.json').write_text(json.dumps(dict(status='green',mutation_cases=len(rows),rows=rows,method='Real direct-operands source accesses fixed C700 outside its actual PRG but inside its declared capacity. Complete frontend observer queries certify both actual image extents; their wrong extent, observed image and observed stack mutations must all be rejected. No code or hardware-memory exemption is added.',sha256={str(p):digest(p)for p in files}),indent=2)+'\n')
print('three false actual-image observer certificates rejected')
