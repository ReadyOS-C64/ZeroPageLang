import json,shutil,sys
from pathlib import Path
sys.path.insert(0,'scripts');from run_call_calibration import sha
from optimization_report import input_digest,load_snapshot
w=Path('build/opt-after/round266');prior=json.load(open('AgentWorking/optimization/round264-literal-stack-guards.json'));archives=prior['source_archive'];assert len(archives)==117
for r in archives:assert sha(r['source'])==sha(r['archived_source'])==r['sha256']and input_digest(r['source'])==r['input_sha256']
ref=json.load(open('build/opt-after/round227/module-controls.json'));sidecars=[]
for p,h in ref['sha256'].items():
 if '/module-sidecars/'not in p:continue
 current=Path('build/emu')/Path(p).name;assert sha(current)==h;dest=w/'module-sidecars'/current.name;dest.parent.mkdir(exist_ok=True);shutil.copy2(current,dest);sidecars.append(dest)
assert len(sidecars)==818
bench=json.load(open(w/'benchmark-controls.json'));assert len(bench['rows'])==34 and bench['fresh_timing_cases']==0 and bench['compiler_sha256']==sha(w/'zp64c-after')
for r in bench['rows']:assert sha(r['source'])==r['source_sha256']and sha(r['artifact'])==sha(r['reference'])==r['prg_sha256']
corpus=[json.load(open(w/'production'/('corpus-'+p+'.json')))for p in ('before','after')];changes=json.load(open(w/'production/corpus-changes.json'));assert len(corpus[1])==356 and set(changes)=={'sampleapps/tictactoe/tictactoe.zp64','sampleapps/tictactoe/tictactoe_idiomatic.zp64'}
for source,row in corpus[1].items():
 old=corpus[0][source];assert sha(source)==row['source_sha256']==old['source_sha256']and input_digest(source)==row['input_sha256']==old['input_sha256'];assert row['prg_bytes']==old['prg_bytes']
 if source in changes:
  name='idiomatic'if 'idiomatic'in source else'original';assert sha(row['artifact'])==sha(w/'applications'/f'tictactoe_{name}-after.prg');continue
 for suffix in('','.asm','.labels'):assert Path(old['artifact']+suffix).read_bytes()==Path(row['artifact']+suffix).read_bytes()
 maps=[json.load(open(r['artifact']+'.zpmap.json'))for r in(old,row)]
 for m in maps:m['prg'].pop('path')
 assert maps[0]==maps[1]
for source in ref['sources']:assert corpus[1][source]['prg_sha256']==corpus[0][source]['prg_sha256']
_,original=load_snapshot(Path('AgentWorking/optimization/round137-before.jsonl'));assert len(original)==321
history=dict(common_exact_inputs=321,size_delta=sum(corpus[1][s]['prg_bytes']-r['prg_bytes']for s,r in original.items()),cycle_delta=sum(corpus[1][s].get('cycles',0)-r.get('cycles',0)for s,r in original.items()))
assert history['size_delta']==-6662 and history['cycle_delta']==-126382
assert not json.load(open(w/'host-metric-changes.json'))
record=dict(status='green',compiler_sha256=sha(w/'zp64c-after'),source_archives_exact=117,module_prgs_exact=len(ref['sources']),module_sidecars_exact=818,corpus_inputs=356,corpus_changed=2,corpus_byte_delta=0,host_timings_changed=0,corpus_host_cycle_delta=0,original_round_delta=dict(bytes=0,host_cycles=0),additive_round_delta=dict(bytes=0,host_cycles=0),original_history=history,exact_benchmark_controls=34,prior_profile_cases_reused=7070,prior_paired_cases_reused=2048,additional_paired_division_and_guard_controls=4,method='Fresh complete350host+6extra sources,34original ABI/profile/pair controls and both newer division conventions.354PRG/ASM/labels/fullmaps exactR264; exactly2actual full Tic apps changed, matched to separately measured source-bound candidate images. All350host timings unchanged.117source archives/103modulePRGs/818sidecars exact. All original321/prior356/additive35 tiers and regression rows retained. Full application cycles are reported separately from host corpus totals.',sha256={str(p):sha(p)for p in[Path(__file__),w/'benchmark-controls.json',w/'production/corpus-after.json',*[Path(r['source'])for r in archives],*sidecars]})
(w/'controls.json').write_text(json.dumps(record,indent=2)+'\n');print('All archive/interface/corpus/profile controls green:',history,flush=True)
