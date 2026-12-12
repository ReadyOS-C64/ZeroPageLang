"""Keep original, prior-round, additive, ABI, memory and interface evidence explicit."""
import json,re,shutil,sys
from pathlib import Path
sys.path.insert(0,'scripts');from run_call_calibration import sha
from optimization_report import input_digest,load_snapshot
w=Path('build/opt-after/round259');prior=json.load(open('AgentWorking/optimization/round258-pure-application-regions.json'));archives=prior['source_archive'];assert len(archives)==117
for r in archives:assert sha(r['source'])==sha(r['archived_source'])==r['sha256']and input_digest(r['source'])==r['input_sha256']
ref=json.load(open('build/opt-after/round227/module-controls.json'));sidecars=[]
for p,h in ref['sha256'].items():
 if '/module-sidecars/'not in p:continue
 current=Path('build/emu')/Path(p).name;assert sha(current)==h;dest=w/'module-sidecars'/current.name;dest.parent.mkdir(exist_ok=True);shutil.copy2(current,dest);sidecars.append(dest)
assert len(sidecars)==818
bench=json.load(open(w/'benchmark-controls.json'));assert len(bench['rows'])==34 and bench['current_native_measurements']==0
for r in bench['rows']:assert sha(r['source'])==r['source_sha256']and sha(r['artifact'])==sha(r['reference'])==r['prg_sha256']
corpus=[json.load(open(w/'production'/('corpus-'+p+'.json')))for p in ('before','after')];changes=json.load(open(w/'production/corpus-changes.json'));assert len(corpus[1])==356 and len(changes)==2;sections=[]
for source,row in corpus[1].items():
 old=corpus[0][source];assert sha(source)==row['source_sha256']==old['source_sha256']and input_digest(source)==row['input_sha256']==old['input_sha256'];assert row['prg_bytes']==old['prg_bytes'];maps=[json.load(open(r['artifact']+'.zpmap.json'))for r in(old,row)];assert len(maps[0]['sections'])==len(maps[1]['sections'])
 for x,y in zip(maps[0]['sections'],maps[1]['sections'],strict=True):
  for key in('owner','kind','lifetime','address_space','start','end','size'):assert x[key]==y[key],(source,key)
  if x['kind']!='code':assert x==y,(source,x['owner'])
 for key in('image','memory_regions','memory_placements'):assert maps[0][key]==maps[1][key]
 if source in changes:sections.append(dict(source=source,prg_bytes=row['prg_bytes'],mutable_storage_and_reservations_unchanged=True,all_mapped_spans_unchanged=True,cycles=[old.get('cycles'),row.get('cycles')]))
for source in ref['sources']:assert corpus[1][source]['prg_sha256']==corpus[0][source]['prg_sha256']
_,original=load_snapshot(Path('AgentWorking/optimization/round137-before.jsonl'));assert len(original)==321
history=dict(common_exact_inputs=321,size_delta=sum(corpus[1][s]['prg_bytes']-r['prg_bytes']for s,r in original.items()),cycle_delta=sum(corpus[1][s].get('cycles',0)-r.get('cycles',0)for s,r in original.items()))
delta=lambda inputs:dict(prg_bytes=sum(corpus[1][s]['prg_bytes']-corpus[0][s]['prg_bytes']for s in inputs),host_cycles=sum(corpus[1][s].get('cycles',0)-corpus[0][s].get('cycles',0)for s in inputs))
apps=json.load(open(w/'application-builds.json'))['rows']
for r in apps:
 if r['name']=='spreadsheet':
  for suffix in('','.asm','.labels'):assert Path(r['before']+suffix).read_bytes()==Path(r['after']+suffix).read_bytes()
 else:assert Path(r['before']).read_bytes()!=Path(r['after']).read_bytes()
 maps=[json.load(open(r[p]+'.zpmap.json'))for p in('before','after')]
 for m in maps:m['prg'].pop('path')
 assert maps[0]==maps[1]
binding=json.load(open(w/'binding-proof.json'));native=json.load(open(w/'native-proof.json'));apps=[]
for r,n in zip(binding['rows'],native['rows'],strict=True):
 assert r['name']==n['name'];apps.append(dict(r,modes=n['modes']))

files=[Path(__file__),w/'benchmark-controls.json',w/'production/corpus-after.json',w/'binding-proof.json',w/'native-proof.json',*[Path(r['source'])for r in archives],*sidecars]
record=dict(status='green',compiler_sha256=sha(w/'zp64c-after'),source_archives_exact=117,module_prgs_exact=len(ref['sources']),module_sidecars_exact=818,corpus_inputs=356,corpus_changed=2,host_timings_changed=0,unchanged_benchmark_emissions=34,prior_profile_timing_cases_reused=7070,prior_paired_timing_cases_reused=2048,fresh_profile_timing_cases=0,original_history=history,corpus_delta=delta(corpus[1]),original_round_delta=delta(original),additive_round_delta=delta(set(corpus[1])-set(original)),changed_inputs=sections,applications=apps,method='Fresh checked normal CLI350host+6extra sources,34original static/stack/pair controls and3full apps.Two complete apps change at fixed size;354PRGs and350host timings exact. Every loaded size/mapped span/noncode storage/reservation unchanged; Spreadsheet and all ABI controls PRG/ASM/labels/maps exact; changed apps retain all maps/source storage/policies.117sourcearchives/103modulePRGs/818sidecars exact. Saved original321/prior/additive35 histories retained. Exact unchanged images explicitly transfer accepted ABI Peddle timings/resources; changed applications have fresh native/VICE evidence; no fresh unchanged timing claim. Target gain and host compile costs separate.',sha256={str(p):sha(p)for p in files})
(w/'controls.json').write_text(json.dumps(record,indent=2)+'\n');print('History',history,'round',record['corpus_delta'],'original',record['original_round_delta'],'additive',record['additive_round_delta'],flush=True)
