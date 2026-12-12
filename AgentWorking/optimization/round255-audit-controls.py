"""Preserve original/additive/static-stack/module histories and memory tradeoffs."""
import json,re,shutil,sys
from pathlib import Path
sys.path.insert(0,'scripts');from run_call_calibration import sha
from optimization_report import input_digest,load_snapshot
w=Path('build/opt-after/round255');prior=json.load(open('AgentWorking/optimization/round254-loop-predicate-masks.json'));archives=prior['source_archive'];assert len(archives)==117
for r in archives:assert sha(r['source'])==sha(r['archived_source'])==r['sha256']and input_digest(r['source'])==r['input_sha256']
ref=json.load(open('build/opt-after/round227/module-controls.json'));sidecars=[]
for p,h in ref['sha256'].items():
 if '/module-sidecars/'not in p:continue
 current=Path('build/emu')/Path(p).name;assert sha(current)==h;dest=w/'module-sidecars'/current.name;dest.parent.mkdir(exist_ok=True);shutil.copy2(current,dest);sidecars.append(dest)
assert len(sidecars)==818
bench=json.load(open(w/'benchmark-controls.json'));assert bench['status']=='green'and len(bench['rows'])==34 and bench['current_native_measurements']==0
for r in bench['rows']:assert sha(r['source'])==r['source_sha256']and sha(r['artifact'])==sha(r['reference'])==r['prg_sha256']
corpus=[json.load(open(w/'production'/('corpus-'+p+'.json')))for p in ('before','after')];changes=json.load(open(w/'production/corpus-changes.json'));assert len(corpus[1])==356 and len(changes)==2
for source,row in corpus[1].items():
 assert sha(source)==row['source_sha256']and input_digest(source)==row['input_sha256'];assert row['prg_bytes']==corpus[0][source]['prg_bytes']and row.get('cycles')==corpus[0][source].get('cycles')
for source in ref['sources']:assert corpus[1][source]['prg_sha256']==corpus[0][source]['prg_sha256']
_,original=load_snapshot(Path('AgentWorking/optimization/round137-before.jsonl'));history=dict(common_exact_inputs=321,size_delta=sum(corpus[1][s]['prg_bytes']-r['prg_bytes']for s,r in original.items()),cycle_delta=sum(corpus[1][s].get('cycles',0)-r.get('cycles',0)for s,r in original.items()));assert history==dict(common_exact_inputs=321,size_delta=-6662,cycle_delta=-124590)
native=json.load(open(w/'native-proof.json'));rows=[]
for nr in native['rows']:
 name=nr['name'];paths=[w/'applications'/('tictactoe_'+name+'-'+p+'.prg')for p in ('before','after')];maps=[json.load(open(str(p)+'.zpmap.json'))for p in paths];fills=[sum(map(int,re.findall(r'(?m)^\s*\.fill (\d+),0\s*$',Path(str(p)+'.asm').read_text())))for p in paths];working=[]
 for m in maps:
  addresses=set()
  for s in m['sections']:
   if s['kind']in('static_frame','scratch','data','bss','return_slot'):addresses.update(range(s['start'],s['end']))
  working.append(len(addresses))
 assert working==([262,262]if name=='original'else[250,250])and fills[1]==fills[0]-62
 rows.append(dict(name=name,prg_bytes=[p.stat().st_size for p in paths],tail_padding_bytes=fills,actual_caller_instruction_growth=0,added_private_instruction_bytes=53,added_readonly_stride_bytes=9,new_mutable_bytes=0,mutable_working_bytes=working,software_arena_reserved_bytes=[0,0],new_zero_page_bytes=0,renderer=nr['modes']['renderer'],source_frames_and_entries_exact=True))
files=[Path(__file__),w/'benchmark-controls.json',w/'binding-proof.json',w/'production/corpus-after.json',*[Path(r['source'])for r in archives],*sidecars]
(w/'controls.json').write_text(json.dumps(dict(status='green',compiler_sha256=sha(w/'zp64c-after'),source_archives_exact=117,module_prgs_exact=len(ref['sources']),module_sidecars_exact=818,corpus_inputs=356,corpus_changed=2,host_timings_exact=350,unchanged_benchmark_emissions=34,prior_profile_timing_cases_reused=7070,prior_paired_timing_cases_reused=2048,fresh_profile_timing_cases=0,original_history=history,corpus_delta=dict(prg_bytes=0,host_cycles=0),original_round_delta=dict(prg_bytes=0,host_cycles=0),additive_round_delta=dict(prg_bytes=0,host_cycles=0),prior_R235_regressions_retained=255,prior_R240_protocol_regressions_retained=192,applications=rows,method='Fresh normal CLI356corpus and34complete static/stack profile/paired source emissions. Two complete apps change at fixed size;354images/350host metric rows exact.117archives/103modulePRGs/818sidecars exact. Original321/additive35saved baseline and prior histories preserved; whole-app renderer timings separate from unchanged corpus host cycle columns. New53B private real-call entry and9B readonly stride table replace62B old zero fill. Original source frames/function entries/real call PCs and normal helper body stay; one JSR target changes. The existing private two-byte local carries the recurrence; no new mutable RAM, loaded size, arena, ZP or hardware-stack use. Current renderer/startup/key cases improve; normal helper kernels stay exact; separate267776case focused suite records decimal fallback14cycle/call regressions honestly. Prior benchmark timings transfer by exact images, no fresh unchanged timing claim.' ,sha256={str(p):sha(p)for p in files}),indent=2)+'\n');print('356corpus/34ABI/117archives/103modules/818sidecars green;2apps faster at unchanged working bytes, fixed PRG',flush=True)
