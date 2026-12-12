"""Independently re-read every frozen and installed hash and normal emission."""
import json,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from run_call_calibration import sha
w=Path('build/opt-after/round262');record=json.load(open('AgentWorking/optimization/round262-native-layout-proofs.json'));installed=json.load(open(w/'installation.json'));assert record['status']=='verified'and record['goal_status']=='active'and installed['status']=='green'
for p,h in record['sha256'].items():assert sha(p)==h,p
for p,h in installed['sha256'].items():assert sha(p)==h,p
assert sha('zig-out/bin/zp64c')==installed['installed_sha256']==record['compiler_after_sha256'];assert sha(w/'zp64c-before')==installed['previous_sha256']==record['compiler_before_sha256']
assert len(installed['rows'])==installed['exact_installed_cli_emissions']==15 and installed['vice_steps_transferred']==46
for row in installed['rows']:
 for suffix in ('','.asm','.labels'):assert Path(row['reference']+suffix).read_bytes()==Path(row['installed_artifact']+suffix).read_bytes()
 maps=[json.load(open(row[k]+'.zpmap.json'))for k in ('reference','installed_artifact')]
 for m in maps:m['prg'].pop('path')
 assert maps[0]==maps[1]
subprocess.run([sys.executable,str(w/'record.py'),'--check'],check=True)
(w/'final-installed-audit.json').write_text(json.dumps(dict(status='green',installed_sha256=installed['installed_sha256'],frozen_hashes=len(record['sha256']),installation_hashes=len(installed['sha256']),exact_normal_emissions=15,vice_steps_transferred=46,goal_status='active',method='Independent current reads of every frozen source/proof/history/artifact hash and all installed output hashes, exact15PRG/ASM/label/full normalized map comparisons, installed binary and rollback backup bound; frozen audit rederived. No repeat measurements or new target claims.'),indent=2)+'\n');print('Independent R262 installed audit green:',len(record['sha256']),'frozen hashes and15exact outputs; goal active',flush=True)
