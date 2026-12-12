import json,shutil,sys
from pathlib import Path
sys.path.insert(0,'scripts');from run_call_calibration import sha
from optimization_report import input_digest,load_snapshot
w=Path('build/opt-after/round267');prior=json.load(open('AgentWorking/optimization/round266-loop-argument-hoisting.json'));archives=prior['source_archive'];assert len(archives)==117
for r in archives:assert sha(r['source'])==sha(r['archived_source'])==r['sha256']and input_digest(r['source'])==r['input_sha256']
ref=json.load(open('build/opt-after/round227/module-controls.json'));sidecars=[]
for p,h in ref['sha256'].items():
 if '/module-sidecars/'not in p:continue
 current=Path('build/emu')/Path(p).name;assert sha(current)==h;dest=w/'module-sidecars'/current.name;dest.parent.mkdir(exist_ok=True);shutil.copy2(current,dest);sidecars.append(dest)
assert len(sidecars)==818
bench=json.load(open(w/'benchmark-controls.json'));assert len(bench['rows'])==34 and sum(r['changed']for r in bench['rows'])==1 and bench['compiler_sha256']==sha(w/'zp64c-after')
for r in bench['rows']:assert sha(r['source'])==r['source_sha256']and sha(r['artifact'])==r['prg_sha256']
corpus=[json.load(open(w/'production'/('corpus-'+p+'.json')))for p in ('before','after')];changes=json.load(open(w/'production/corpus-changes.json'));assert len(corpus[1])==356 and set(changes)=={'tests/fixtures/emu/lang/pass/parity/abi/stack_return_forwarding.zp64','tests/fixtures/emu/lang/pass/parity/abi/stack_to_static_bridge.zp64'}
for source,row in corpus[1].items():
 old=corpus[0][source];assert sha(source)==row['source_sha256']==old['source_sha256']and input_digest(source)==row['input_sha256']==old['input_sha256'];assert row['prg_bytes']<=old['prg_bytes']
 if source in changes:continue
 for suffix in('','.asm','.labels'):assert Path(old['artifact']+suffix).read_bytes()==Path(row['artifact']+suffix).read_bytes()
 maps=[json.load(open(r['artifact']+'.zpmap.json'))for r in(old,row)]
 for m in maps:m['prg'].pop('path')
 assert maps[0]==maps[1]
for source in ref['sources']:assert corpus[1][source]['prg_sha256']==corpus[0][source]['prg_sha256']
_,original=load_snapshot(Path('AgentWorking/optimization/round137-before.jsonl'));assert len(original)==321
history=dict(common_exact_inputs=321,size_delta=sum(corpus[1][s]['prg_bytes']-r['prg_bytes']for s,r in original.items()),cycle_delta=sum(corpus[1][s].get('cycles',0)-r.get('cycles',0)for s,r in original.items()))
assert history['size_delta']<=-6662 and history['cycle_delta']<=-126382
assert len(json.load(open(w/'host-metric-changes.json')))==2
delta=lambda sources:dict(prg_bytes=sum(corpus[1][s]['prg_bytes']-corpus[0][s]['prg_bytes']for s in sources),host_cycles=sum(corpus[1][s].get('cycles',0)-corpus[0][s].get('cycles',0)for s in sources))
record=dict(status='green',compiler_sha256=sha(w/'zp64c-after'),source_archives_exact=117,module_prgs_exact=len(ref['sources']),module_sidecars_exact=818,corpus_inputs=356,corpus_changed=2,host_timings_changed=2,original_history=history,corpus_round_delta=delta(corpus[1]),original_round_delta=delta(original),additive_round_delta=delta(set(corpus[1])-set(original)),original_benchmark_emissions=34,unchanged_benchmark_emissions=33,fresh_profile_cases=225,profile_cases_transferred_by_identity=6845,paired_cases_transferred_by_identity=2048,additional_guard_division_controls=4,method='Final checked normal CLI350host+6extra sources and34original profile/ABI controls. Exactly2private ABI fixtures improve and354PRG/ASM/labels/full normalized maps remain exactR266. Original225XOR cases freshly measured;33old controls and all paired static/stack families preserve timings/resources by exact image identity. Changed stack division separately measured on all original5879cases plus5687canonical resource calls. All117source archives/103modulePRGs/818sidecars exact; original321/prior356/additive35 histories remain distinct. Complete apps separately fresh/exact R266; no new full-app gain.',sha256={str(p):sha(p)for p in[Path(__file__),w/'benchmark-controls.json',w/'production/corpus-after.json',*[Path(r['source'])for r in archives],*sidecars]})
assert record['corpus_round_delta']==dict(prg_bytes=-24,host_cycles=-72)
(w/'controls.json').write_text(json.dumps(record,indent=2)+'\n');print('All current controls green',history,record['corpus_round_delta'],record['original_round_delta'],record['additive_round_delta'],flush=True)
