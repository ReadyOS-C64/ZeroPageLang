"""Replay immutable R201 history and certify the installed compiler."""
import json,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from optimization_report import digest,input_digest
w=Path('build/opt-after/round201');r=json.loads(Path('AgentWorking/optimization/round201-post-inline-cleanup.json').read_text());q=subprocess.run([sys.executable,str(w/'record.py'),'--check'],capture_output=True,text=True);print(q.stdout,end='');print(q.stderr,end='',file=sys.stderr);q.check_returncode()
assert digest('zig-out/bin/zp64c')==r['compiler_after_sha256']==digest(w/'zp64c-after')
for file,sha in r['sha256'].items():assert digest(file)==sha,file
for s in r['source_archive']:assert digest(s['source'])==s['sha256']==digest(s['archived_source'])and input_digest(s['source'])==s['input_sha256']
for proof in r['proofs'].values():
 assert proof['status']=='green'
 for file,sha in proof['sha256'].items():assert digest(file)==sha,file
assert not list(Path('src').glob('.r201*.zig'))
print('R201 publication, installed compiler, source archives and exact replay green')
