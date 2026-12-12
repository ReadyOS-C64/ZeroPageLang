"""Transfer prior strong source proof only over exact complete emitted images."""
from pathlib import Path
import json,sys
sys.path.insert(0,'scripts');from optimization_report import digest
w=Path('build/opt-after/round198');base=Path('build/opt-after/round197');record=Path('AgentWorking/optimization/round197-owned-reloads.json');r=json.loads(record.read_text());proof=r['proofs']['sources'];files=[Path(__file__),record,base/'source-proof.json'];pairs=[]
for group in('calls/zeropage-builds.json','controls-after-builds.json','expressions-after/expression-builds.json','xor-after/xor-builds.json','masked-after/masked-builds.json'):
 files.extend([base/group,w/group])
 for a,b in zip(json.loads((base/group).read_text()),json.loads((w/group).read_text()),strict=True):
  assert(a['compiler'],a['workload'],a['source_sha256'])==(b['compiler'],b['workload'],b['source_sha256'])
  for suffix in('','.asm','.labels'):
   x,y=Path(a['artifact']+suffix),Path(b['artifact']+suffix);assert x.read_bytes()==y.read_bytes(),(a['compiler'],a['workload'],suffix);files.extend([x,y])
  x,y=Path(a['artifact']+'.zpmap.json'),Path(b['artifact']+'.zpmap.json');am,bm=[json.loads(p.read_text())for p in(x,y)];am['prg'].pop('path');bm['prg'].pop('path');assert am==bm;files.extend([x,y]);pairs.append(dict(profile=a['compiler'],workload=a['workload'],prg_sha256=digest(b['artifact']),assembly_equal=True,labels_equal=True,complete_map_equal_except_output_path=True))
assert len(pairs)==20 and proof['paired_cases']==487424
for p,sha in proof['sha256'].items():assert digest(p)==sha
substitutions={}
for p,sha in r['sha256'].items():
 if p=='src/codegen/tass64/pipeline.zig':
  archive=Path('AgentWorking/optimization/round197-code-pipeline.zig');before=w/'pipeline-before.zig';assert archive.read_bytes()==before.read_bytes()and digest(archive)==sha;files.extend([archive,before]);substitutions[p]=dict(archive=str(archive),before=str(before),sha256=sha)
 else:assert digest(p)==sha,p
(w/'source-transfer.json').write_text(json.dumps(dict(status='green',fresh_source_pairs=0,prior_source_pairs_transferred=487424,prior_actual_register_checks=2351104,profiles=pairs,source_archive_substitutions=substitutions,method='All20 current profiles retain byte-identical PRG/assembly/labels and identical complete maps except output path. R197 seven-domain strong source proof and every archived input/evidence hash are verified. The intentionally changed pipeline is checked against its immutable R197 archive and exact R198 before backup. Prior pairs are transferred explicitly, not recounted as fresh execution. Current calibration and instruction traces execute separately.',sha256={str(p):digest(p)for p in files}),indent=2)+'\n');print('20 exact images;487424 prior source pairs transferred,0 fresh')
