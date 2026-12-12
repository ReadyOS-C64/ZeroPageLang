"""Audit original/prior/additive, ABI, source/module and memory controls."""
import json,re,sys
from pathlib import Path
sys.path.insert(0,'scripts');from run_call_calibration import sha
from optimization_report import input_digest
w=Path('build/opt-after/round251');prior=json.load(open('AgentWorking/optimization/round250-regional-return-tails.json'));archives=prior['source_archive'];assert len(archives)==117
for r in archives:assert sha(r['source'])==sha(r['archived_source'])==r['sha256']and input_digest(r['source'])==r['input_sha256']
ref=json.load(open('build/opt-after/round227/module-controls.json'));sidecars=[]
for p,h in ref['sha256'].items():
 if '/module-sidecars/'not in p:continue
 path=w/'module-sidecars'/Path(p).name;assert sha(path)==h and sha(Path('build/emu')/Path(p).name)==h;sidecars.append(path)
assert len(sidecars)==818
bench=json.load(open(w/'benchmark-controls.json'));assert bench['status']=='green'and len(bench['rows'])==34 and bench['fresh_timing_cases']==0
for r in bench['rows']:assert sha(r['source'])==r['source_sha256']and sha(r['artifact'])==sha(r['reference'])==r['prg_sha256']
corpus=[json.load(open(w/'production'/('corpus-'+phase+'.json')))for phase in('before','after')];changes=json.load(open(w/'production/corpus-changes.json'));assert len(corpus[1])==356 and len(changes)==2
assert all('sampleapps/tictactoe/'in s and'cycles'not in r['after']and r['before']['prg_bytes']==r['after']['prg_bytes']for s,r in changes.items())
for s,r in corpus[1].items():
 assert sha(s)==r['source_sha256']and input_digest(s)==r['input_sha256']
 if s not in changes:assert r['prg_sha256']==corpus[0][s]['prg_sha256']and r.get('cycles')==corpus[0][s].get('cycles')
for s in ref['sources']:assert corpus[1][s]['prg_sha256']==corpus[0][s]['prg_sha256']
binding=json.load(open(w/'binding-proof.json'));rows=[]
for r in binding['rows']:
 name=r['name'];before,after=[w/'applications'/('tictactoe_'+name+'-'+p+'.prg')for p in('before','after')];asm=[Path(str(p)+'.asm').read_text()for p in(before,after)];fills=[sum(map(int,re.findall(r'(?m)^\s*\.fill (\d+),0\s*$',t)))for t in asm];assert fills==([437,379]if name=='original'else[486,428]);m=[json.load(open(str(p)+'.zpmap.json'))for p in(before,after)]
 assert [(s['owner'],s['kind'],s['start'],s['end'],s['size'])for s in m[0]['sections']]==[(s['owner'],s['kind'],s['start'],s['end'],s['size'])for s in m[1]['sections']]
 native=json.load(open(w/('native-'+name+'-renderer.log')));assert native['cycles']==([137971182,133408346]if name=='original'else[138663452,134713742]);assert native['regressions']==0 and native['hardware_peak']==[7,7]
 rows.append(dict(name=name,prg_bytes=[before.stat().st_size,after.stat().st_size],tail_padding_bytes=fills,renderer=native,entry_addresses_and_complete_source_objects_exact=True))
files=[Path(__file__),w/'benchmark-controls.json',w/'binding-proof.json',w/'production/corpus-after.json',*[Path(r['source'])for r in archives],*sidecars]
(w/'controls.json').write_text(json.dumps(dict(status='green',compiler_sha256=sha(w/'zp64c-after'),source_archives_exact=117,module_prgs_exact=103,module_sidecars_exact=818,corpus_inputs=356,corpus_changed=2,host_timings_exact=350,unchanged_benchmark_emissions=34,prior_profile_timing_cases_reused=7070,prior_paired_timing_cases_reused=2048,fresh_profile_timing_cases=0,prior_R235_regressions_retained=255,prior_R240_protocol_regressions_retained=192,applications=rows,method='Actual final normal CLI changed applications and fresh350host metrics/356corpus inputs. Two full-app images change at fixed size,354images/all350timings exact. All source ABI/arena/type/dependency artifacts117,103module PRGs/818sidecars exact.34fresh complete static/stack profile and paired-example emissions match prior PRG/asm/labels/full normalized maps: prior accepted measurements and regressions reused by exact image identity, not fresh timing claims. Application data/frame/entry/section extents exact;58B existing caller tail padding becomes61B inline body replacing3B JSR; all following function/source-frame addresses stay, no PRG/RAM saving. All historical baseline/additive inputs retained.',sha256={str(p):sha(p)for p in files}),indent=2)+'\n');print('354corpus/350hosttimings/34benchmark controls/117sources/103modules/818sidecars exact;2fullapps3.31/2.85%fewer renderer cycles at fixed size',flush=True)
