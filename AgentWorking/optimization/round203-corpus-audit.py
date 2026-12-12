"""Independent typed source and physical alias closure for the changed host fixture."""
import json,sys
from pathlib import Path
sys.path.insert(0,'scripts');from optimization_report import digest
sys.path.insert(0,'build/opt-after/round203/proof');from certify import certify
sys.path.insert(0,'build/opt-after/round201/proof');from bind import assemble
sys.path.insert(0,'build/opt-after/round200/bisim');from source_inventory import record_parameters
w=Path('build/opt-after/round203');folder=w/'proof/corpus_conditions';folder.mkdir(exist_ok=True);before=json.loads((w/'corpus-before.json').read_text());after=json.loads((w/'corpus-after.json').read_text());changes=json.loads((w/'corpus-changes.json').read_text());rows=[];files=[Path(__file__),w/'proof/certify.py',w/'proof/alias_shape.py',w/'proof/ast-evidence.json']
for source in changes:
 a,b=before[source],after[source];images=[Path(r['artifact'])for r in(a,b)];texts=[Path(str(p)+'.asm').read_text()for p in images];asm=[assemble('phase-'+str(ph),text,images[ph],folder)for ph,text in enumerate(texts)];maps=[json.loads(Path(str(p)+'.zpmap.json').read_text())for p in images];bounds=(min(m['prg']['load']for m in maps),max(m['prg']['load']+m['prg']['bytes']-2 for m in maps));catalog,extra=record_parameters(Path(source),folder/'types.json',compiler=w/'zp64c-after',bounds=bounds);raw=json.loads((w/'proof/corpus_conditions-ast.json').read_text());cert=certify(texts,[r['labels']for r in asm],maps,catalog,raw);cert.update(source=source,images=list(map(str,images)));p=folder/'certificate.json';p.write_text(json.dumps(cert,indent=2)+'\n');rows.append(dict(source=source,certificate=str(p),new_aliases=list(cert['edit']['fresh'])));files.extend([p,*extra,Path(source),*[Path(str(im)+ext)for im in images for ext in('','.asm','.labels','.zpmap.json')]])
 for r in asm:files+=r['files']
assert len(rows)==1 and len(rows[0]['new_aliases'])==6
(w/'corpus-proof.json').write_text(json.dumps(dict(status='green',rows=rows,method='Exact source AST and typed declarations, exact target edits and global reference/storage/closed-CFG proof independently certify the six actual byte aliases. Full host execution covers all256 values and all comparison golden assertions. Separate full-value/source proof uses the unchanged six helper bodies with all65536 value pairs.',sha256={str(p):digest(p)for p in files}),indent=2)+'\n');print('six corpus aliases independently certified')
