"""Independent assembler/type/literal certificates for every changed profile."""
import json,sys
from pathlib import Path
from certify import certify
sys.path.insert(0,'build/opt-after/round201/proof');from bind import assemble
sys.path.insert(0,'scripts');from optimization_report import digest
w=Path('build/opt-after/round207');out=w/'proof';rows=[];files=[Path(__file__),out/'certify.py',out/'inventory-proof.json'];inventories=json.loads((out/'inventory-proof.json').read_text())
for name,sha in inventories['sha256'].items():assert digest(name)==sha;files.append(Path(name))
for r in json.loads((w/'probe/profile-builds.json').read_text()):
 if not r['changed']:continue
 name=r['compiler']+'-'+r['workload'];folder=out/name;folder.mkdir(exist_ok=True);images=[Path(r['reference_artifact']),Path(r['artifact'])];texts=[Path(str(p)+'.asm').read_text()for p in images];asm=[assemble('phase-'+str(ph),text,images[ph],folder)for ph,text in enumerate(texts)];ip=out/(name+'-source.json');inventory=json.loads(ip.read_text());cert=certify(texts,asm,inventory);assert images[0].stat().st_size-images[1].stat().st_size==8*len(cert['fresh']);path=folder/'certificate.json';path.write_text(json.dumps(dict(cert,images=list(map(str,images)),source=r['source'],inventory=str(ip)),indent=2)+'\n');rows.append(dict(profile=r['compiler'],workload=r['workload'],pointer_slots=len(cert['fresh']),code_bytes_removed=6*len(cert['fresh']),data_bytes_removed=2*len(cert['fresh']),certificate=str(path)));files.extend([path,ip,Path(r['source']),*[Path(str(p)+ext)for p in images for ext in('','.asm','.labels','.zpmap.json')]])
 for a in asm:files+=a['files']
 print(name,len(cert['fresh']),'complete original pointer snapshots certified',flush=True)
assert len(rows)==21 and sum(r['pointer_slots']for r in rows)==70
(out/'static-proof.json').write_text(json.dumps(dict(status='green',profiles=21,pointer_slots=70,rows=rows,method='Independent exact same-line edits: only adjacent actual STA/STX stores become typed source-identity publications and whole canonical two-byte allocations disappear. Complete original raw frontend pointer declaration/child/volatile/many qualifiers, immutable literal initializer and static frame slot kind/width/type agree; independent real assembler anchors bind both actual images and every remaining data span. All symbolic references, aliases/escaped addresses and original constant register producers at all140 stores are independently checked. Existing global numeric/arena guards are retained; this certificate does not claim an independent general static indirect-pointer range proof. Additional runtime effective-address disjointness/publication/CPU/HW/source checks remain required before production acceptance.',sha256={str(p):digest(p)for p in files}),indent=2)+'\n')
