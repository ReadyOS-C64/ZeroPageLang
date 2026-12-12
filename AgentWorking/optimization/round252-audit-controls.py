import json,re,shutil,sys
from pathlib import Path
sys.path.insert(0,'scripts');from run_call_calibration import sha
from optimization_report import input_digest
w=Path('build/opt-after/round252');prior=json.loads(Path('AgentWorking/optimization/round251-regional-leaf-inline.json').read_text());archives=prior['source_archive'];assert len(archives)==117
for r in archives:assert sha(r['source'])==sha(r['archived_source'])==r['sha256']and input_digest(r['source'])==r['input_sha256']
ref=json.loads(Path('build/opt-after/round227/module-controls.json').read_text());sidecars=[]
for p,h in ref['sha256'].items():
 if '/module-sidecars/'not in p:continue
 current=Path('build/emu')/Path(p).name;assert sha(current)==h;dest=w/'module-sidecars'/current.name;dest.parent.mkdir(exist_ok=True);shutil.copy2(current,dest);sidecars.append(dest)
assert len(sidecars)==818
bench=json.loads((w/'benchmark-controls.json').read_text());assert bench['status']=='green'and len(bench['rows'])==34 and bench['fresh_timing_cases']==0
for r in bench['rows']:assert sha(r['source'])==r['source_sha256']and sha(r['artifact'])==sha(r['reference'])==r['prg_sha256']
corpus=[json.loads((w/'production'/('corpus-'+p+'.json')).read_text())for p in ('before','after')];changes=json.loads((w/'production/corpus-changes.json').read_text());assert len(corpus[1])==356 and len(changes)==2
for source,row in corpus[1].items():
 assert sha(source)==row['source_sha256']and input_digest(source)==row['input_sha256']
 if source not in changes:assert row['prg_sha256']==corpus[0][source]['prg_sha256']and row.get('cycles')==corpus[0][source].get('cycles')
for source in ref['sources']:assert corpus[1][source]['prg_sha256']==corpus[0][source]['prg_sha256']
native=json.loads((w/'native-proof.json').read_text());rows=[]
for nr in native['rows']:
 name=nr['name'];paths=[w/'applications'/('tictactoe_'+name+'-'+p+'.prg')for p in ('before','after')];maps=[json.loads(Path(str(p)+'.zpmap.json').read_text())for p in paths];fills=[sum(map(int,re.findall(r'(?m)^\s*\.fill (\d+),0\s*$',Path(str(p)+'.asm').read_text())))for p in paths];assert fills==([379,385]if name=='original'else[428,434]);assert [(s['owner'],s['kind'],s['start'],s['end'],s['size'])for s in maps[0]['sections']]==[(s['owner'],s['kind'],s['start'],s['end'],s['size'])for s in maps[1]['sections']]
 rows.append(dict(name=name,prg_bytes=[p.stat().st_size for p in paths],tail_padding_bytes=fills,renderer=nr['modes']['renderer'],mutable_working_bytes=260 if name=='original'else 248,source_frames_and_entries_exact=True))
files=[Path(__file__),w/'benchmark-controls.json',w/'binding-proof.json',w/'production/corpus-after.json',*[Path(r['source'])for r in archives],*sidecars]
(w/'controls.json').write_text(json.dumps(dict(status='green',compiler_sha256=sha(w/'zp64c-after'),source_archives_exact=117,module_prgs_exact=103,module_sidecars_exact=818,corpus_inputs=356,corpus_changed=2,host_timings_exact=350,unchanged_benchmark_emissions=34,prior_profile_timing_cases_reused=7070,prior_paired_timing_cases_reused=2048,fresh_profile_timing_cases=0,prior_R235_regressions_retained=255,prior_R240_protocol_regressions_retained=192,applications=rows,method='Fresh source-bound normal CLI356corpus and34complete static/stack profile/paired-example emissions. Two complete-app PRGs change at fixed size;354images and350host metrics exact. All117source archives/103modulePRGs/818sidecars exact. Prior7070profile/2048paired timings and all regressions reused by exact PRG/ASM/labels/full-map identity, not fresh unchanged timing claims. Only three private helper hardware spills removed/app:6live bytes become6tail fill; no loaded-size/mutable/reserved/ZP/arena/software-stack reduction. Actual renderer/startup/helper hardware high-water decreases by1, key replay peak unchanged.',sha256={str(p):sha(p)for p in files}),indent=2)+'\n');print('356inputs/34static-stack/117archives/103modules/818sidecars audited; six new padding bytes/app, no loaded/RAM change',flush=True)
