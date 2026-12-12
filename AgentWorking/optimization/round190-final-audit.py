"""Verify all frozen evidence, source/code archives and exact record replay."""
import contextlib,io,json,runpy,sys
from pathlib import Path
sys.path.insert(0,'scripts');from optimization_report import digest
w=Path('build/opt-after/round190');out=Path('AgentWorking/optimization');main=out/'round190-forwarded-parameter-alias.json';record=json.loads(main.read_text());hashes={}
def collect(value):
 if isinstance(value,dict):
  table=value.get('sha256')
  if isinstance(table,dict):
   for path,sha in table.items():assert path not in hashes or hashes[path]==sha;hashes[path]=sha
  for child in value.values():collect(child)
 elif isinstance(value,list):
  for child in value:collect(child)
collect(record)
for path,sha in hashes.items():assert digest(Path(path))==sha,path
for row in record['source_archive']:assert digest(Path(row['source']))==row['sha256']==digest(Path(row['archived_source']))
assert (w/'record.py').read_bytes()==(out/'round190-record.py').read_bytes()
with contextlib.redirect_stdout(io.StringIO()):runpy.run_path(str((w/'record.py').resolve()),run_name='__main__')
assert json.loads(main.read_text())==record
publication=[Path('AgentWorking/FORWARDED_PARAMETER_ALIAS_R190.md'),Path('AgentWorking/NEXT_FEATURE_PLAN.md'),Path('AgentWorking/LEARNINGS.md'),Path('AgentWorking/OPTIMIZATION_FINDINGS.md'),Path('AgentWorking/SESSION_NOTES.md'),Path('docs/abi.md'),Path('docs/memory-model.md'),Path('docs/testing.md'),Path('examples/benchmarks/calls/README.md')];publication_rows=[]
for path in publication:
 archive=out/('round190-publication-'+str(path).replace('/','-'));text=path.read_text()
 if archive.exists():assert archive.read_text()==text
 else:archive.write_text(text)
 publication_rows.append(dict(source=str(path),archive=str(archive),sha256=digest(archive)))
result=dict(status='green',evidence_hashes=len(hashes),source_archives=len(record['source_archive']),exact_record_replay=True,compiler_sha256=record['compiler_after_sha256'],publication=publication_rows,sha256={str(path):digest(path)for path in[main,Path(__file__),out/'round190-implementation.patch',out/'round190-before.jsonl',out/'round190-after.jsonl']})
(w/'final-audit.json').write_text(json.dumps(result,indent=2)+'\n');archive=out/'round190-final-audit.json';text=json.dumps(result,indent=2)+'\n'
if archive.exists():assert archive.read_text()==text
else:archive.write_text(text)
print(len(hashes),'evidence hashes;',len(record['source_archive']),'source archives; exact record replay and publication archives green')
