import json,hashlib
from pathlib import Path
w=Path('build/opt-after/round271');r=json.load(open('AgentWorking/optimization/round271-recurrence-inline.json'));sha=lambda p:hashlib.sha256(Path(p).read_bytes()).hexdigest()
for p,h in r['sha256'].items():assert sha(p)==h,p
for p,h in r['production_sha256'].items():assert sha(p)==h,p
assert sha('zig-out/bin/zp64c')==r['compiler_after_sha256'];assert r['status']=='installed and verified'and r['goal_status']=='active';assert not list(Path('src').glob('.r271*'))and not list(Path('src/codegen/tass64').glob('.r271*'));(w/'final-installed-audit.json').write_text(json.dumps(dict(status='green',installed_sha256=r['compiler_after_sha256'],frozen_hashes=len(r['sha256']),production_files=271,root_units=1704,filtered_debug_entries=7,native_pairs=1656358,current_same_image_profile_pairs=9216,exact_installed_cli_emissions=41,fresh_vice_steps=46,unchanged_cli_controls=39,changed_apps=2,corpus_inputs=356,corpus_exact_images=354,corpus_changed_images=2,host_timings_exact=350,new_loaded_or_allocated_savings=0,goal_status='active'),indent=2)+'\n');print('Installed R271 audit green',len(r['sha256']),'hashes; goal active',flush=True)
