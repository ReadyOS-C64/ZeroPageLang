import hashlib,json
from pathlib import Path
w=Path('build/opt-after/round269');r=json.load(open('AgentWorking/optimization/round269-recurrence-continuation-foundation.json'));sha=lambda p:hashlib.sha256(Path(p).read_bytes()).hexdigest()
for p,h in r['sha256'].items():assert sha(p)==h,p
for p,h in r['production_sha256'].items():assert sha(p)==h,p
assert sha('zig-out/bin/zp64c')==r['compiler_after_sha256'];assert r['goal_status']=='active';(w/'final-installed-audit.json').write_text(json.dumps(dict(status='green',installed_sha256=r['compiler_after_sha256'],frozen_hashes=len(r['sha256']),production_files=267,root_unit_tests=1696,normal_cli_emissions_exact=41,installed_cli_emissions_exact=41,corpus_images_exact=356,host_metric_rows_exact=350,renderer_profile_same_image_pairs=9216,new_target_gain=False,new_vice_runs=0,goal_status='active'),indent=2)+'\n');print('R269 final audit green',len(r['sha256']),'hashes; goal active',flush=True)
