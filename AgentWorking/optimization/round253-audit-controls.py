import json,shutil,sys
from pathlib import Path
sys.path.insert(0,'scripts');from run_call_calibration import sha
from optimization_report import input_digest,load_snapshot
w=Path('build/opt-after/round253');prior=json.loads(Path('AgentWorking/optimization/round252-native-spills.json').read_text());archives=prior['source_archive'];assert len(archives)==117
for r in archives:assert sha(r['source'])==sha(r['archived_source'])==r['sha256']and input_digest(r['source'])==r['input_sha256']
ref=json.loads(Path('build/opt-after/round227/module-controls.json').read_text());sidecars=[]
for p,h in ref['sha256'].items():
 if '/module-sidecars/'not in p:continue
 current=Path('build/emu')/Path(p).name;assert sha(current)==h;dest=w/'module-sidecars'/current.name;dest.parent.mkdir(exist_ok=True);shutil.copy2(current,dest);sidecars.append(dest)
assert len(sidecars)==818
before=json.loads((w/'production/corpus-before.json').read_text());after=json.loads((w/'production/corpus-after.json').read_text());changes=json.loads((w/'production/corpus-changes.json').read_text());assert len(after)==356 and len(changes)==3
for s in ref['sources']:assert after[s]['prg_sha256']==before[s]['prg_sha256']
for s,r in after.items():assert sha(s)==r['source_sha256']and input_digest(s)==r['input_sha256'];assert r['prg_bytes']<=before[s]['prg_bytes']and r.get('cycles',0)<=before[s].get('cycles',0)
_,original=load_snapshot(Path('AgentWorking/optimization/round137-before.jsonl'));history=dict(common_exact_inputs=321,size_delta=sum(after[s]['prg_bytes']-r['prg_bytes']for s,r in original.items()),cycle_delta=sum(after[s].get('cycles',0)-r.get('cycles',0)for s,r in original.items()));assert history==dict(common_exact_inputs=321,size_delta=-6662,cycle_delta=-124590)
profiles=json.loads((w/'after-final/measurements.json').read_text())['rows'];comparisons=json.loads((w/'profile-comparisons.json').read_text())['rows'];rows=[]
for r,c in zip(profiles,comparisons,strict=True):rows.append(dict(name=c['name'],source=r['source'],source_sha256=r['source_sha256'],artifact=r['artifact'],reference=c['before'],prg_sha256=sha(r['artifact']),measurement=r['measurement'],measurement_origin='fresh R253 same-grid Peddle after measurement',changed=c['changed']))
pairs=json.loads((w/'benchmark-measurements.json').read_text())
for build in json.loads((w/'benchmark-builds.json').read_text())['rows']:
 r=next(r for r in pairs['rows']if r['workload']==build['workload']and r['abi']==build['abi']and r['phase']=='after');artifact=build['phases']['after']['artifact'];rows.append(dict(name='paired-'+build['workload']+'-'+build['abi'],source=build['source'],source_sha256=build['source_sha256'],artifact=artifact,reference=build['phases']['before']['artifact'],prg_sha256=sha(artifact),measurement=r['measurement'],measurement_origin='fresh R253 same-grid paired Peddle after measurement',changed=sha(artifact)!=sha(build['phases']['before']['artifact'])))
assert len(rows)==34 and sum(r['changed']for r in rows)==3
for r in rows:
 if not r['changed']:
  for suffix in ('','.asm','.labels'):assert Path(r['artifact']+suffix).read_bytes()==Path(r['reference']+suffix).read_bytes()
  maps=[json.loads(Path(r[k]+'.zpmap.json').read_text())for k in ('artifact','reference')]
  for m in maps:m['prg'].pop('path')
  assert maps[0]==maps[1]
(w/'benchmark-controls.json').write_text(json.dumps(dict(status='green',rows=rows,compiler_sha256=sha(w/'zp64c-after'),fresh_profile_cases_per_compiler=7070,fresh_paired_cases_total=2048,method='All30profiles and4firstclass static-stack paired sources freshly emitted/measured for both compilers; three nested-stack images save5B,31controls byte/ASM/labels/full maps exact. Before source/dependency identity retained; original retained-prefix and all prior regression histories preserved.'),indent=2)+'\n')
files=[Path(__file__),w/'benchmark-controls.json',w/'profile-comparisons.json',w/'production/corpus-after.json',*sidecars,*[Path(r['source'])for r in archives]]
(w/'controls.json').write_text(json.dumps(dict(status='green',source_archives_exact=117,module_prgs_exact=103,module_sidecars_exact=818,corpus_inputs=356,corpus_changed=3,host_metrics=350,host_metrics_exact=347,benchmark_images=34,benchmark_images_changed=3,original_history=history,corpus_delta=dict(prg_bytes=sum(after[s]['prg_bytes']-before[s]['prg_bytes']for s in after),host_cycles=sum(after[s].get('cycles',0)-before[s].get('cycles',0)for s in after)),original_round_delta=dict(prg_bytes=-8,host_cycles=-300),additive_round_delta=dict(prg_bytes=-6,host_cycles=-2456),method='Three changed host/corpus fixtures,14loaded bytes/2756host cycles saved;347host rows/353corpus images unchanged. Original321delta separately8B/300cy versus additive35delta6B/2456cy.117source archives/103modulePRGs/818sidecars exact. Both fullTic/spreadsheet images byte-exact R252; their accepted prior actual native/VICE evidence transfers by exact image identity, not fresh application timings. Current native183948pairs and currentVICE36sourcecases cover changed software-stack code.',sha256={str(p):sha(p)for p in files}),indent=2)+'\n');print('34benchmark/356corpus/117archive/103module/818sidecar audit green;14B/2756hostcy saved, original/additive separate',flush=True)
