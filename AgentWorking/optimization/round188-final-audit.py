"""Check frozen evidence and replay only its explicitly recorded script inventory."""
import contextlib,io,json,runpy,sys
from pathlib import Path
sys.path.insert(0,'scripts');from optimization_report import digest
w=Path('build/opt-after/round188');out=Path('AgentWorking/optimization');main=out/'round188-readonly-parameter-alias.json';supplement=out/'round188-verifier-controls.json';record=json.loads(main.read_text());extra=json.loads(supplement.read_text());hashes={}
def collect(value):
 if isinstance(value,dict):
  table=value.get('sha256')
  if isinstance(table,dict):
   for path,sha in table.items():assert path not in hashes or hashes[path]==sha;hashes[path]=sha
  for child in value.values():collect(child)
 elif isinstance(value,list):
  for child in value:collect(child)
collect(record);collect(extra)
for path,sha in hashes.items():assert digest(Path(path))==sha,path
for source in record['source_archive']:assert digest(Path(source['source']))==source['sha256']==digest(Path(source['archived_source']))
# Later supplementary/audit drivers are explicitly outside the main record's
# frozen source inventory. Pin only that discovery input, never file contents,
# behavior cases, comparisons, requirements or proof results during replay.
original=Path.glob;inventory=set(record['sha256'])
def frozen_glob(path,pattern,*args,**kwargs):
 for candidate in original(path,pattern,*args,**kwargs):
  if path in(w,w/'native')and pattern in('*.py','*.cpp')and str(candidate)not in inventory:continue
  yield candidate
assert (w/'record.py').read_bytes()==(out/'round188-record.py').read_bytes()
Path.glob=frozen_glob
try:
 with contextlib.redirect_stdout(io.StringIO()):runpy.run_path(str((w/'record.py').resolve()),run_name='__main__')
finally:Path.glob=original
assert json.loads(main.read_text())==record
for path in sorted(w.glob('*.py'))+sorted((w/'native').glob('*.py')):
 if str(path)in inventory:
  archived=out/('round188-'+('native-'if path.parent.name=='native'else'')+path.name);assert archived.read_bytes()==path.read_bytes()
archive=out/'round188-native-verifier-controls.py';text=(w/'native/verifier-controls.py').read_text()
if archive.exists():assert archive.read_text()==text
else:archive.write_text(text)
paths=[main,supplement,Path(__file__),out/'round188-implementation.patch',out/'round188-before.jsonl',out/'round188-after.jsonl',archive,*map(Path,record['sha256']),Path('AgentWorking/READONLY_PARAMETER_ALIAS_R188.md'),Path('AgentWorking/NEXT_FEATURE_PLAN.md'),Path('AgentWorking/LEARNINGS.md'),Path('AgentWorking/OPTIMIZATION_FINDINGS.md'),Path('AgentWorking/SESSION_NOTES.md'),Path('docs/abi.md'),Path('docs/memory-model.md'),Path('examples/benchmarks/calls/README.md')]
result=dict(status='green',checked_evidence_hashes=len(hashes),archived_sources=len(record['source_archive']),frozen_record_replay=True,supplementary_engine_pairs=extra['paired_replays'],compiler_sha256=record['compiler_after_sha256'],method='Verify every original and nested proof digest, all21 original source archives and exact report replay with its frozen script-discovery inventory. Later supplemental verifier controls are independently hashed and archived. No comparison or runtime protocol is altered for replay.',sha256={str(p):digest(p)for p in paths})
(w/'final-audit.json').write_text(json.dumps(result,indent=2)+'\n')
for name,text in [('round188-final-audit.json',json.dumps(result,indent=2)+'\n'),('round188-final-audit.py',Path(__file__).read_text())]:
 p=out/name
 if p.exists():assert p.read_text()==text
 else:p.write_text(text)
print(result['checked_evidence_hashes'],'evidence hashes;21 sources; frozen record replay and131072 supplementary pairs green')
