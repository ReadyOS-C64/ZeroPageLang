"""Read-only R187 evidence audit and byte-identical archive replay."""
import json,subprocess,sys
from pathlib import Path
if not __debug__:raise SystemExit('Verification requires assertions')
sys.path.insert(0,'scripts');from optimization_report import digest
w=Path('build/opt-after/round187');out=Path('AgentWorking/optimization');record=out/'round187-source-aware-dead-copies.json';data=json.loads(record.read_text());hashes={}
def walk(value):
 if isinstance(value,list):
  for row in value:walk(row)
 elif isinstance(value,dict):
  for key,v in value.items():
   if key in ('sha256','parameter_evidence')and isinstance(v,dict):
    for filename,sha in v.items():
     assert isinstance(sha,str)and len(sha)==64
     assert filename not in hashes or hashes[filename]==sha,(filename,'conflicting evidence hash')
     hashes[filename]=sha
   else:walk(v)
walk(data)
for filename,sha in hashes.items():assert digest(filename)==sha,filename
for row in data['source_archive']:assert Path(row['source']).read_bytes()==Path(row['archived_source']).read_bytes()and digest(row['archived_source'])==row['source_sha256']
assert len(data['source_archive'])==20
assert digest(w/'zp64c-after')==digest(Path('zig-out/bin/zp64c'))==data['compiler_after_sha256']
assert not list(Path('src').glob('.r187*.zig'))
assert data['combined_rounds137_187']==dict(common_artifacts=321,size_delta=-5486,cycles_delta=-71355)
assert data['total_size_delta']==-5 and data['total_cycles_delta']==-108
assert data['proofs']['corpus_layout']['executed_deleted_transfer_cycles']==108
assert data['proofs']['corpus_layout']['branch_page_cycle_delta']==data['proofs']['corpus_layout']['indexed_page_cycle_delta']==0
assert data['proofs']['primitives']['paired_cases']==4128768
for name in ('primitive-check.cpp','primitive-generate.py','primitives.py'):assert(w/name).read_bytes()==(out/('round187-'+name)).read_bytes()
assert(w/'primitives/cases.json').read_bytes()==(out/'round187-primitive-cases.json').read_bytes()
before={str(p):digest(p)for p in out.glob('round187*')};q=subprocess.run([sys.executable,str(w/'record.py')],capture_output=True,text=True);(w/'record-replay.log').write_text(q.stdout+q.stderr);q.check_returncode();assert before=={str(p):digest(p)for p in out.glob('round187*')}
result=dict(status='green',unique_evidence_hashes=len(hashes),source_archives=20,primitive_source_archives=4,all_referenced_hashes_equal=True,byte_width_supplement_verified=True,branch_page_supplement_verified=True,compiler_matches_frozen=True,temporary_source_modules_absent=True,record_replays_byte_identically=True,method='Read-only audit of all R187 primary/proof/corpus/matrix SHA and parameter evidence, all20 source archives, four primitive driver/source copies, exact opcodes and executed timing categories. Replay the R187 record and require every archived round187 file byte-identical. No claim that the remaining overall optimizer goal is complete.',sha256={str(p):digest(p)for p in(Path(__file__),record,w/'record.py',w/'record-replay.log')})
text=json.dumps(result,indent=2)+'\n';target=out/'round187-final-audit.json'
if target.exists():assert target.read_text()==text
else:target.write_text(text)
(out/'round187-final-audit.py').write_text(Path(__file__).read_text());print(len(hashes),'unique evidence hashes verified;20 source copies, four primitive sources and replay agree')
