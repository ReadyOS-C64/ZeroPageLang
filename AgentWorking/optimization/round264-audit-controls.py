"""Retain original/prior/additive/ABI/public interface and complete-app controls."""
import json,shutil,sys
from pathlib import Path
sys.path.insert(0,'scripts');from run_call_calibration import sha
from optimization_report import input_digest,load_snapshot
w=Path('build/opt-after/round264');prior=json.load(open('AgentWorking/optimization/round263-word-funnel.json'));archives=prior['source_archive'];assert len(archives)==117
for r in archives:assert sha(r['source'])==sha(r['archived_source'])==r['sha256']and input_digest(r['source'])==r['input_sha256']
ref=json.load(open('build/opt-after/round227/module-controls.json'));sidecars=[]
for p,h in ref['sha256'].items():
 if '/module-sidecars/'not in p:continue
 current=Path('build/emu')/Path(p).name;assert sha(current)==h;dest=w/'module-sidecars'/current.name;dest.parent.mkdir(exist_ok=True);shutil.copy2(current,dest);sidecars.append(dest)
assert len(sidecars)==818
bench=json.load(open(w/'benchmark-controls.json'));assert len(bench['rows'])==34 and bench['current_native_measurements']==2 and bench['compiler_sha256']==sha(w/'zp64c-after')
for r in bench['rows']:
 assert sha(r['source'])==r['source_sha256']and sha(r['artifact'])==r['prg_sha256']
 if not r['changed']:assert sha(r['reference'])==r['prg_sha256']
corpus=[json.load(open(w/'production'/('corpus-'+p+'.json')))for p in ('before','after')];changes=json.load(open(w/'production/corpus-changes.json'));assert len(corpus[1])==356 and len(changes)==9
for source,row in corpus[1].items():
 old=corpus[0][source];assert sha(source)==row['source_sha256']==old['source_sha256']and input_digest(source)==row['input_sha256']==old['input_sha256'];assert row['prg_bytes']==old['prg_bytes']
 if source in changes:continue
 for suffix in('','.asm','.labels'):assert Path(old['artifact']+suffix).read_bytes()==Path(row['artifact']+suffix).read_bytes()
 maps=[json.load(open(r['artifact']+'.zpmap.json'))for r in(old,row)]
 for m in maps:m['prg'].pop('path')
 assert maps[0]==maps[1]
for source in ref['sources']:assert corpus[1][source]['prg_sha256']==corpus[0][source]['prg_sha256']
_,original=load_snapshot(Path('AgentWorking/optimization/round137-before.jsonl'));assert len(original)==321
history=dict(common_exact_inputs=321,size_delta=sum(corpus[1][s]['prg_bytes']-r['prg_bytes']for s,r in original.items()),cycle_delta=sum(corpus[1][s].get('cycles',0)-r.get('cycles',0)for s,r in original.items()))
delta=lambda inputs:dict(prg_bytes=sum(corpus[1][s]['prg_bytes']-corpus[0][s]['prg_bytes']for s in inputs),host_cycles=sum(corpus[1][s].get('cycles',0)-corpus[0][s].get('cycles',0)for s in inputs))
apps=json.load(open(w/'application-builds.json'))['rows']
for r in apps:
 for suffix in('','.asm','.labels'):assert Path(r['before']+suffix).read_bytes()==Path(r['after']+suffix).read_bytes()
 maps=[json.load(open(r[p]+'.zpmap.json'))for p in('before','after')]
 for m in maps:m['prg'].pop('path')
 assert maps[0]==maps[1]
files=[Path(__file__),w/'benchmark-controls.json',w/'production/corpus-after.json',w/'application-builds.json',*[Path(r['source'])for r in archives],*sidecars]
record=dict(status='green',compiler_sha256=sha(w/'zp64c-after'),source_archives_exact=117,module_prgs_exact=len(ref['sources']),module_sidecars_exact=818,corpus_inputs=356,corpus_changed=len(changes),host_timings_changed=len(json.load(open(w/'host-metric-changes.json'))),unchanged_benchmark_emissions=32,prior_profile_timing_cases_reused=6588,prior_paired_timing_cases_reused=2048,fresh_profile_timing_cases=482,new_paired_native_cases=sum(r['metrics']['pairs']for r in json.load(open(w/'targeted/measurements.json'))['rows']),original_history=history,corpus_delta=delta(corpus[1]),original_round_delta=delta(original),additive_round_delta=delta(set(corpus[1])-set(original)),applications=apps,method='Final checked normal CLI350host+6extra sources,34original ABI/profile/pair controls and3fullapps. Nine corpus images/timingrows improve,zero loaded-size change; remaining347PRG/ASM/labels/fullmaps exactR263.32prior benchmarkcontrols unchanged; original482cases for2changed profiles freshly timed percompiler,6588otherprofilecases and2048priorpairedcases explicitly transferred byexactidentity. Fullwidth paired division also freshly emitted:static unchanged/stackguard improved on exact prior5879inputs.117archives/103modulePRGs/818sidecars exact. Preserve original321/prior356/additive35 histories/regressions and fullapp/native/VICE transferlimits.',sha256={str(p):sha(p)for p in files})
(w/'controls.json').write_text(json.dumps(record,indent=2)+'\n');print('356exact images/history',history,'round',record['corpus_delta'],flush=True)
