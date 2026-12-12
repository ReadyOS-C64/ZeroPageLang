"""Replay frozen history, exact sources and installed production compiler."""
import json,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from optimization_report import digest,input_digest
w=Path('build/opt-after/round203');q=subprocess.run([sys.executable,str(w/'record.py'),'--check'],capture_output=True,text=True);print(q.stdout,end='');print(q.stderr,end='',file=sys.stderr);q.check_returncode();r=json.loads(Path('AgentWorking/optimization/round203-byte-parameter-alias.json').read_text());assert digest('zig-out/bin/zp64c')==r['compiler_after_sha256']==digest(w/'zp64c-after')
for file,sha in r['sha256'].items():assert digest(file)==sha,file
for row in r['source_archive']:assert digest(row['source'])==row['sha256']==digest(row['archived_source'])and input_digest(row['source'])==row['input_sha256']
assert not list(Path('src').glob('.r203*.zig'))and not Path('src/codegen/tass64/.r203_alias_probe.zig').exists();print('R203 installed compiler, provenance, all24 profiles and source archives green')
