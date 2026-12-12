import json,sys
from pathlib import Path
from certify import certify
sys.path.insert(0,'scripts');from optimization_report import digest
sys.path.insert(0,'build/opt-after/round201/proof');from bind import assemble
w=Path('build/opt-after/round213');out=w/'proof';rows=[];files=[Path(__file__),out/'certify.py',out/'inventory-proof.json']
for r in json.loads((w/'stage-combined/profile-builds.json').read_text()):
 if not r['changed']:continue
 name=r['compiler']+'-'+r['workload'];folder=out/name;images=list(map(Path,(r['reference_artifact'],r['artifact'])));texts=[Path(str(p)+'.asm').read_text()for p in images];a=[assemble(str(ph),text,images[ph],folder)for ph,text in enumerate(texts)];source=out/(name+'-source.json');certificate=certify(texts,a,json.loads(source.read_text()));path=folder/'certificate.json';path.write_text(json.dumps(certificate,indent=2)+'\n');rows.append(dict(name=name,source=r['source'],images=list(map(str,images)),certificate=str(path)));files.extend([path,source,*[p for em in a for p in em['files']]]);print(name,len(certificate['groups']),'groups',len(certificate['publications']),'complete typed publications',flush=True)
(out/'certificates.json').write_text(json.dumps(dict(status='green',rows=rows,method='Independent exact whole-emission matcher for three machine recipes; complete original AST/frame/type inventories, unchanged real frame/call/capacity/trap code, retained actual publications and separately modeled straight-line post-edit read/kill closure. Fresh64tass anchors bind actual bytes and section footprints. Native endpoint/ordered-event proof is still separate.',sha256={str(p):digest(p)for p in files}),indent=2)+'\n')
