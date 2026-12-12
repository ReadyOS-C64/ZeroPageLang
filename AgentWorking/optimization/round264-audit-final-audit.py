import json,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts')
from run_call_calibration import sha
w=Path('build/opt-after/round264')
record=json.loads(Path('AgentWorking/optimization/round264-literal-stack-guards.json').read_text())
installed=json.loads((w/'installation.json').read_text())
for p,h in record['sha256'].items():assert sha(p)==h,p
for p,h in installed['sha256'].items():assert sha(p)==h,p
assert sha('zig-out/bin/zp64c')==installed['installed_sha256']==record['compiler_after_sha256']
assert installed['exact_installed_cli_emissions']==len(installed['rows'])==28
assert installed['fresh_vice_steps']==12 and installed['vice_steps_transferred']==46
for row in installed['rows']:
 for suffix in ('','.asm','.labels'):assert Path(row['reference']+suffix).read_bytes()==Path(row['installed_artifact']+suffix).read_bytes()
 maps=[json.loads(Path(row[key]+'.zpmap.json').read_text())for key in ('reference','installed_artifact')]
 for m in maps:m['prg'].pop('path')
 assert maps[0]==maps[1]
subprocess.run([sys.executable,str(w/'record.py'),'--check'],check=True)
(w/'final-installed-audit.json').write_text(json.dumps(dict(status='green',installed_sha256=installed['installed_sha256'],
    frozen_hashes=len(record['sha256']),exact_installed_emissions=28,fresh_native_pairs=6361,isolated_native_packet_pairs=384,fresh_vice_steps=12,
    prior_vice_steps_transferred_by_exact_app_identity=46,goal_status='active'),indent=2)+'\n')
print('R264 installed final audit green; goal remains active',flush=True)
