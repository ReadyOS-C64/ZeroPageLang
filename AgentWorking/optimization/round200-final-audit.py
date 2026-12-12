"""Replay frozen R200 record and inspect final installed/source/archive identity."""
import json,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from optimization_report import digest,input_digest
w=Path('build/opt-after/round200');report=Path('AgentWorking/optimization/round200-late-closed-inline.json');r=json.loads(report.read_text())
q=subprocess.run([sys.executable,str(w/'record.py'),'--check'],capture_output=True,text=True);print(q.stdout,end='');print(q.stderr,end='',file=sys.stderr);q.check_returncode()
assert digest('zig-out/bin/zp64c')==r['compiler_after_sha256']==digest(w/'zp64c-after')
for file,sha in r['sha256'].items():assert digest(file)==sha,file
for source in r['source_archive']:
 assert digest(source['source'])==source['sha256']==digest(source['archived_source']);assert input_digest(source['source'])==source['input_sha256']
for proof in r['proofs'].values():
 assert proof['status']=='green'
 for file,sha in proof['sha256'].items():assert digest(file)==sha,file
assert not list(Path('src').glob('.r200*.zig'))
print('R200 publication, exact replay, compiler and',len(r['source_archive']),'source archives green')
