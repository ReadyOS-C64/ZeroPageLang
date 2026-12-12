"""Read-only comparison freeze and byte-identical replay audit."""
import json,subprocess,sys
from pathlib import Path
if not __debug__:raise SystemExit('Verification requires assertions')
sys.path.insert(0,'scripts');from optimization_report import digest
w=Path('build/opt-after/round185');out=Path('AgentWorking/optimization');record=out/'round185-pinned-calling-comparison.json';data=json.loads(record.read_text());hashes={}
def walk(value):
 if isinstance(value,list):
  for row in value:walk(row)
 elif isinstance(value,dict):
  for key,v in value.items():
   if key=='sha256'and isinstance(v,dict):
    for filename,sha in v.items():
     assert filename not in hashes or hashes[filename]==sha
     hashes[filename]=sha
   else:walk(v)
walk(data)
for filename,sha in hashes.items():assert digest(filename)==sha,filename
for row in data['source_archive']:assert Path(row['source']).read_bytes()==Path(row['archived_source']).read_bytes()and digest(row['archived_source'])==row['source_sha256']
assert len(data['source_archive'])==21 and data['reproduced_competitor_images']==12
assert digest('zig-out/bin/zp64c')==data['compiler_sha256']
oldcontrols=Path('build/opt-after/round151/control-builds.json');newcontrols=Path('build/opt-after/round184/controls-after-builds.json')
for old,new in zip(json.loads(oldcontrols.read_text()),json.loads(newcontrols.read_text()),strict=True):assert (old['compiler'],old['workload'],old['source_sha256'])==(new['compiler'],new['workload'],new['source_sha256'])
before={str(p):digest(p)for p in out.glob('round185*')};q=subprocess.run([sys.executable,str(w/'record.py')],capture_output=True,text=True);(w/'record-replay.log').write_text(q.stdout+q.stderr);q.check_returncode();assert before=={str(p):digest(p)for p in out.glob('round185*')}
result=dict(status='green',unique_evidence_hashes=len(hashes),source_copies=21,all_referenced_hashes_equal=True,record_replays_byte_identically=True,default_control_sources_match_r151=True,compiler_unchanged=True,sha256={str(p):digest(p)for p in [Path(__file__),record,w/'record.py',w/'record-replay.log',oldcontrols,newcontrols]})
text=json.dumps(result,indent=2)+'\n';target=out/'round185-final-audit.json'
if target.exists():assert target.read_text()==text
else:target.write_text(text)
(out/'round185-final-audit.py').write_text(Path(__file__).read_text());print(len(hashes),'evidence hashes checked;21 source copies and byte-identical replay passed')
