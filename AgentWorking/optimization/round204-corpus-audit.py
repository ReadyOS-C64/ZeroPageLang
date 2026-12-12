"""Independent source/type/global read and closed-window proof for every changed corpus image."""
import json,sys
from pathlib import Path
sys.path.insert(0,'scripts');from optimization_report import digest
sys.path.insert(0,'build/opt-after/round204/proof');from certify import certify
sys.path.insert(0,'build/opt-after/round201/proof');from bind import assemble
sys.path.insert(0,'build/opt-after/round200/bisim');from source_inventory import record_parameters
w=Path('build/opt-after/round204');before=json.loads((w/'corpus-before.json').read_text());after=json.loads((w/'corpus-after.json').read_text());changes=json.loads((w/'corpus-changes.json').read_text());rows=[];files=[Path(__file__),w/'proof/certify.py',w/'proof/unread_shape.py',Path('build/opt-after/round203/proof/alias_shape.py'),w/'proof/ast-evidence.json']
for source in changes:
 name='corpus-'+Path(source).stem;folder=w/'proof'/name;folder.mkdir(exist_ok=True);images=[Path(r[source]['artifact'])for r in(before,after)];texts=[Path(str(p)+'.asm').read_text()for p in images];asm=[assemble('phase-'+str(ph),text,images[ph],folder)for ph,text in enumerate(texts)];maps=[json.loads(Path(str(p)+'.zpmap.json').read_text())for p in images];bounds=(min(m['prg']['load']for m in maps),max(m['prg']['load']+m['prg']['bytes']-2 for m in maps));catalog,extra=record_parameters(Path(source),folder/'types.json',compiler=w/'zp64c-after',bounds=bounds);raw=json.loads((w/'proof'/(name+'-ast.json')).read_text());cert=certify(texts,[r['labels']for r in asm],maps,catalog,raw);cert.update(source=source,images=list(map(str,images)));p=folder/'certificate.json';p.write_text(json.dumps(cert,indent=2)+'\n');rows.append(dict(source=source,certificate=str(p),elided_snapshots=list(cert['edit']['fresh'])));files.extend([p,*extra,Path(source),*[Path(str(im)+ext)for im in images for ext in('','.asm','.labels','.zpmap.json')]])
 for r in asm:files+=r['files']
assert len(rows)==3
(w/'corpus-proof.json').write_text(json.dumps(dict(status='green',rows=rows,method='Actual complete source AST/catalogs, exact edits and global physical zero-read/storage/closed-window certificates bind each changed corpus snapshot. No producer, retained read, hardware instruction or source token is discarded. Full host execution and independent golden/opcode/page replay are separate layers.',sha256={str(p):digest(p)for p in files}),indent=2)+'\n');print('three corpus unread snapshots independently certified')
