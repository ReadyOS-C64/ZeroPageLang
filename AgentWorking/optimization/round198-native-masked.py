"""Fresh existing leaf integer/source/hardware oracles for the new masked pair."""
import json,subprocess,sys
from pathlib import Path
from support import pair,check,w,n
sys.path.insert(0,'scripts');from optimization_report import digest
manifests=[w/('masked-'+phase)/'masked-builds.json'for phase in('before','after')];builds=[json.loads(p.read_text())for p in manifests];rows=[];files=[Path(__file__),*manifests,n/'compare-loans',n/'compare-loans.cpp',n/'hardware_audit.py']
for a,b in zip(*builds,strict=True):
 assert(a['compiler'],a['workload'],a['source_sha256'])==(b['compiler'],b['workload'],b['source_sha256'])and a['workload']=='leaf'
 images=[Path(r['artifact'])for r in(a,b)];source=Path(a['source']);name=a['compiler'];bundle=pair(name,source,images);files+=bundle['files'];core,extra=check(name,images,bundle,[l['benchmark']for l in bundle['labels']],[0,0],1);files+=extra
 assert core['verification_kind']=='fresh_peddle'and core['cases']==69632
 rows.append(dict(compiler=name,workload='leaf',observed=core));print(name,core['cases'],core['cycles'],'source/ABI/core proof green',flush=True)
(n/'masked-proof.json').write_text(json.dumps(dict(status='green',paired_cases=sum(r['observed']['cases']for r in rows),strong_repeated_pairs=0,rows=rows,method='Unchanged independent R193 core source comparator executes every word seed/count1 and16 edge seeds/all256 byte counts, in four rotating SP contexts. Exact raw CPU/call/return/source values, complete parameter snapshots and read points, ordered ports, resident/ordinary RAM, active hardware bytes, software frame ownership, canaries and balance remain. The core excludes inactive hardware bytes; exact temporary lifetime rules have separate all-status primitive proofs and actual instruction certificates. No full-hardware repeat is claimed by this proof.',sha256={str(p):digest(p)for p in files}),indent=2)+'\n')
