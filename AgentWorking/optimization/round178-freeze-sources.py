"""Save complete benchmark source content beside the immutable R178 evidence."""
import json,sys
from pathlib import Path
sys.path.insert(0,'scripts');from optimization_report import digest
w=Path('build/opt-after/round178');out=Path('AgentWorking/optimization');record=out/'round178-zero-high-masks.json';saved=json.loads(record.read_text());inventories=[saved['sha256'],*[p['sha256']for p in saved['proofs'].values()]];rows=[];files=[Path(__file__),record]
for profile,manifest in [('primary',w/'calls/zeropage-builds.json'),('default-entry',w/'controls-after-builds.json'),('expression-chain',w/'expressions-after/expression-builds.json')]:
 for r in json.loads(manifest.read_text()):rows.append((profile+'-'+r['compiler']+'-'+r['workload'],Path(r['source']),r['source_sha256']))
for profile in('public','bounded','word_bounded'):
 for abi in('static','stack'):
  source=Path('examples/benchmarks/calls')/(profile+'_shift_'+abi+'.zp64');values={d[str(source)]for d in inventories if str(source)in d};assert len(values)==1;rows.append((profile+'-'+abi,source,values.pop()))
assert len(rows)==20;entries=[]
for name,source,expected in rows:
 assert digest(source)==expected;target=out/('round178-source-'+name+'.zp64');text=source.read_text()
 if target.exists():assert target.read_text()==text
 else:target.write_text(text)
 assert digest(target)==expected;entries.append(dict(name=name,source=str(source),source_sha256=expected,archived_source=str(target)));files.extend((source,target))
proof=dict(status='green',sources=20,rows=entries,method='Complete source copies for all14 original measured profiles and six public byte/word parameter examples. Every original source digest matches the actual R178 compile manifest or frozen proof inventory; each archived source is byte-identical. This adds reproducible source content without changing the existing frozen record.',sha256={str(f):digest(f)for f in files})
outputs={'round178-source-content.json':json.dumps(proof,indent=2)+'\n','round178-freeze-sources.py':Path(__file__).read_text()}
for name,text in outputs.items():
 p=out/name
 if p.exists():assert p.read_text()==text
 else:p.write_text(text)
print('archived20 exact source inputs')
