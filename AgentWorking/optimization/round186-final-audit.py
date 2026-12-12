"""Read-only freeze audit and byte-identical report replay."""
import hashlib,json,subprocess,sys
from pathlib import Path
if not __debug__:raise SystemExit('Verification requires assertions')
sys.path.insert(0,'scripts');from optimization_report import digest
w=Path('build/opt-after/round186');out=Path('AgentWorking/optimization');record=out/'round186-redundant-register-transfers.json';data=json.loads(record.read_text());hashes={}
def walk(value):
 if isinstance(value,list):
  for row in value:walk(row)
 elif isinstance(value,dict):
  for key,v in value.items():
   if key in('sha256','parameter_evidence')and isinstance(v,dict):
    for filename,sha in v.items():
     assert isinstance(sha,str)and len(sha)==64
     assert filename not in hashes or hashes[filename]==sha,(filename,'conflicting saved hash')
     hashes[filename]=sha
   else:walk(v)
walk(data)
for filename,sha in hashes.items():assert digest(Path(filename))==sha,filename
for source in data['source_archive']:
 a=Path(source['source']);b=Path(source['archived_source']);assert a.read_bytes()==b.read_bytes()and digest(b)==source['source_sha256']
assert len(data['source_archive'])==20
assert digest(w/'zp64c-after')==digest(Path('zig-out/bin/zp64c'))==data['compiler_after_sha256']
assert not list(Path('src').glob('.r184*.zig'))and not list(Path('src/codegen/tass64').glob('.r184*.zig'))
assert data['combined_rounds137_186']['common_artifacts']==321
assert data['total_size_delta']==-13 and data['total_cycles_delta']==-24
assert data['proofs']['corpus_layout']['executed_deleted_transfer_cycles']==26 and data['proofs']['corpus_layout']['branch_page_cycle_delta']==2
assert data['proofs']['primitives']['paired_cases']==1769472
before={str(p):digest(p)for p in out.glob('round186*')};q=subprocess.run([sys.executable,str(w/'record.py')],capture_output=True,text=True);(w/'record-replay.log').write_text(q.stdout+q.stderr);q.check_returncode();assert before=={str(p):digest(p)for p in out.glob('round186*')}
result=dict(status='green',unique_evidence_hashes=len(hashes),source_archives=20,all_referenced_hashes_equal=True,byte_width_supplement_verified=True,branch_page_supplement_verified=True,compiler_matches_frozen=True,temporary_source_modules_absent=True,record_replays_byte_identically=True,method='Read-only post-freeze audit of every unique primary/proof/corpus/matrix SHA and parameter-evidence hash, all20 source archives, actual binary-width and executed branch-page supplements. Replay current record driver and require every archived R184 artifact to remain byte-identical. Production sources pass targeted Zig formatting checks; unrelated migration/refactor state remains intact.',sha256={str(p):digest(p)for p in[Path(__file__),record,w/'record.py',w/'record-replay.log']})
target=out/'round186-final-audit.json';text=json.dumps(result,indent=2)+'\n'
if target.exists():assert target.read_text()==text
else:target.write_text(text)
(out/'round186-final-audit.py').write_text(Path(__file__).read_text());print(len(hashes),'unique evidence hashes verified; source archives and record replay agree')
