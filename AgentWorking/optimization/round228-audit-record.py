"""Freeze verified R228 application coverage and preserve all prior histories."""
import difflib,json,sys
from pathlib import Path
sys.path.insert(0,'scripts');from run_call_calibration import sha
from optimization_report import input_digest,load_snapshot,TIMING_MODEL
w=Path('build/opt-after/round228');out=Path('AgentWorking/optimization');destination=out/'round228-application-leaf-regions.json';prior_path=out/'round227-mixed-width-stack-compare.json';prior=json.load(open(prior_path));before=sha(w/'zp64c-before');after=sha(w/'zp64c-verified');assert before==prior['compiler_after_sha256']=='169eeaf613710ed9811edc5465a15c277c946761860b7bd263daf51779a979ef';assert after==sha(w/'zp64c-after')=='659d9b27509820cccfab03140a05c61d52644ba2cf494aa04ae7282a8bc8956e';assert sha('zig-out/bin/zp64c')in(before,after)
names=['compiler-build-evidence.json','renderer-comparison.json','native-proof.json','native-original-proof.json','source-proof.json','source-proof-original.json','word-packet-proof.json','adverse/proof.json','controls.json','vice/proof.json','vice-original/proof.json','benchmark-builds.json','benchmark-measurements.json']
proofs={};docs={};files={Path(__file__),w/'install.py',prior_path}
for name in names:
 p=w/name;d=json.load(open(p));assert d['status']=='green',name
 for path,h in d.get('sha256',{}).items():assert sha(path)==h,path;files.add(Path(path))
 proofs[name]=dict(path=str(p),sha256=sha(p));docs[name]=d;files.add(p)
assert docs['compiler-build-evidence.json']['binary_sha256']==after
for p,h in docs['compiler-build-evidence.json']['sha256'].items():assert sha(p)==h,p
assert not list(Path('src').rglob('*r228*'))
assert'1547/1547 tests passed'in(w/'unit-accepted.log').read_text();assert'host-emulated 241 language pass, 571 language compile-fail, 9 language runtime-fail, 109 smoke cases'in(w/'host-accepted.log').read_text();assert'section marker verification passed: 74 fixtures'in(w/'sections-accepted.log').read_text()
corpus=[json.load(open(w/'production'/('corpus-'+phase+'.json')))for phase in('before','after')];assert len(corpus[0])==len(corpus[1])==356 and corpus[0].keys()==corpus[1].keys();changes=json.load(open(w/'production/corpus-changes.json'));assert set(changes)=={'sampleapps/tictactoe/tictactoe.zp64','sampleapps/tictactoe/tictactoe_idiomatic.zp64'}
for source,b in corpus[1].items():
 a=corpus[0][source];assert a['source_sha256']==b['source_sha256']==sha(source)and a['input_sha256']==b['input_sha256']==input_digest(source);assert a['prg_bytes']==b['prg_bytes']and a.get('cycles')==b.get('cycles');files.add(Path(source))
 for row in(a,b):assert sha(row['artifact'])==row['prg_sha256'];files.update(Path(row['artifact']+suffix)for suffix in('','.asm','.labels','.zpmap.json'))
 if source not in changes:assert a['prg_sha256']==b['prg_sha256']
_,original=load_snapshot(out/'round137-before.jsonl');assert len(original)==321 and all(corpus[1][s]['input_sha256']==r['input_sha256']for s,r in original.items());history=dict(common_exact_inputs=321,size_delta=sum(corpus[1][s]['prg_bytes']-r['prg_bytes']for s,r in original.items()),cycle_delta=sum(corpus[1][s].get('cycles',0)-r.get('cycles',0)for s,r in original.items()));assert history==dict(common_exact_inputs=321,size_delta=-6526,cycle_delta=-121991)
controls=docs['controls.json'];assert controls['source_archive_unchanged']==117 and controls['module_placement_prgs_exact']==103 and controls['module_sidecars_exact']==818 and controls['profiles_exact']==30 and controls['fresh_profile_cases']==7070
profile=json.load(open(w/'after/measurements.json'));assert profile['compiler_sha256']==after and profile['fresh_native_calls']==7070
for row in profile['rows']:
 assert sha(row['artifact'])==row['files']['workload.prg'];files.update(Path(row['artifact']+suffix)for suffix in('','.asm','.labels','.zpmap.json'))
bench=docs['benchmark-measurements.json'];assert len(bench['comparisons'])==4 and sum(r['measurement']['cases']for r in bench['rows'])==2048 and all(r['cycles'][0]==r['cycles'][1]and r['prg_bytes'][0]==r['prg_bytes'][1]and not r['regressions']for r in bench['comparisons'])
for row in bench['rows']:assert row['compiler_sha256']==(before if row['phase']=='before'else after)
renderer=docs['renderer-comparison.json'];assert renderer['compiler_sha256']==after and(renderer['cycles_before'],renderer['cycles_after'],renderer['cases'],renderer['regressions'])==(197529301,187030001,4608,0)
assert docs['source-proof.json']['padding_bytes']==48 and docs['source-proof-original.json']['padding_bytes']==84
native=[docs[p]['result']for p in('native-proof.json','native-original-proof.json','word-packet-proof.json')];assert[n['pairs']for n in native]==[1658371,1658371,4194304]and sum(n['pairs']for n in native)==7511046
assert all(n['main_startup_cases']==32 and n['regressions']==0 for n in native[:2]);assert len(docs['adverse/proof.json']['source_declines'])==6 and docs['adverse/proof.json']['native_fault_rejected']
vice=[docs[p]for p in('vice/proof.json','vice-original/proof.json')];assert sum(len(d['rows'])for d in vice)==4 and sum(r['steps']for d in vice for r in d['rows'])==92
archives=prior['source_archive'];assert len(archives)==117
for row in archives:assert sha(row['source'])==sha(row['archived_source'])==row['sha256']and input_digest(row['source'])==row['input_sha256'];files.update((Path(row['source']),Path(row['archived_source'])))
outputs={};patch='';old_build=json.load(open('build/opt-after/round227/compiler-build-evidence.json'))
for name in('placement_domains.zig','word_high_load.zig','pipeline.zig','ram_reload_availability.zig','leaf_region_layout.zig'):
 source=Path('src/codegen/tass64')/name;baseline=w/'pre-source'/name
 if baseline.exists():assert sha(baseline)==old_build['sha256'][str(source)];oldtext=baseline.read_text()
 else:assert str(source)not in old_build['sha256'];oldtext=''
 outputs['round228-code-'+name]=source.read_text();patch+=''.join(difflib.unified_diff(oldtext.splitlines(keepends=True),source.read_text().splitlines(keepends=True),fromfile='a/'+str(source),tofile='b/'+str(source)));files.add(source)
outputs['round228-implementation.patch']=patch
for name,source in [('design',Path('AgentWorking/APPLICATION_LEAF_REGIONS_DESIGN_R228.md')),('next-plan',Path('AgentWorking/NEXT_FEATURE_PLAN.md'))]:outputs['round228-'+name+'.md']=source.read_text();files.add(source)
for source in('sampleapps/tictactoe/tictactoe.zp64','sampleapps/tictactoe/tictactoe_idiomatic.zp64'):outputs['round228-application-'+Path(source).name]=Path(source).read_text();files.add(Path(source))
outputs['round228-qa-word-packet.zp64']=(w/'word_packet.zp64').read_text()
for name in('record.py','install.py','source-proof.py','source-proof-original.py','native-run.py','native-run-original.py','measure.py','adverse.py','word_packet.py','native.cpp','word_native.cpp'):
 p=w/name
 if p.exists():outputs['round228-audit-'+name]=p.read_text()
for phase,rows in zip(('before','after'),corpus):
 meta=dict(format='zeropage-optimization-v1',round=228,phase=phase,compiler_sha256=before if phase=='before'else after,timing_model=TIMING_MODEL);outputs['round228-'+phase+'.jsonl']='\n'.join(json.dumps(row,sort_keys=True)for row in[meta,*[rows[s]for s in sorted(rows)]])+'\n'
outputs['round228-profile-builds.json']=json.dumps(profile['rows'],indent=2)+'\n';outputs['round228-paired-benchmark-measurements.json']=json.dumps(bench,indent=2)+'\n'
for p in w.rglob('*'):
 if p.is_file()and p.name not in('installation.json','record.log','audit.log','install.log')and'installed-smoke'not in p.parts and'__pycache__'not in p.parts:files.add(p)
files.update(p for p in Path('src').rglob('*')if p.is_file()and p.suffix in('.zig','.asm'));files.update(Path(p)for p in('AgentWorking/LEARNINGS.md','AgentWorking/SESSION_NOTES.md','AgentWorking/OPTIMIZATION_FINDINGS.md','docs/abi.md','docs/language.md','docs/memory-model.md','examples/benchmarks/loops/README.md','../zeropage-tooling/bin/zig','../zeropage-tooling/bin/64tass','build/opt-after/round137/libc-sdk26.txt','build/opt-after/round151/calibration-peddle-built.dylib'))
record=dict(status='green',round=228,compiler_before_sha256=before,compiler_after_sha256=after,prior_optimization_record=str(prior_path),corpus_exact_inputs=356,corpus_exact_images=354,corpus_host_metrics_exact=350,corpus_application_changes=list(changes),corpus_prg_byte_delta=0,corpus_host_cycle_delta=0,original321_history=history,application_renderer=renderer,application_startup=[dict(source=source,contexts=32,cycles_before=r['main_startup_cycles_before']//32-6,cycles_after=r['main_startup_cycles_after']//32-6,external_harness_cycles_excluded=6,full_interactive_timing=False)for source,r in zip(('sampleapps/tictactoe/tictactoe_idiomatic.zp64','sampleapps/tictactoe/tictactoe.zp64'),native)],application_prg_bytes=[7677,7518],application_live_loads_removed=[16,28],application_tail_padding_bytes=[48,84],application_loaded_and_working_ram_unchanged=True,idiomatic_named_working_bytes=248,original_named_working_bytes=260,profiles=30,fresh_candidate_profile_cases=7070,paired_static_stack_sources=4,paired_benchmark_executions=2048,paired_benchmark_comparisons=bench['comparisons'],source_archives_unchanged=117,source_archive=archives,module_placement_prgs_exact=103,module_sidecars_exact=818,native_pairs=7511046,native_pair_groups=native,source_decline_checks=6,native_fault_checks=1,zig_tests=1547,section_roundtrips=74,vice_complete_app_runs=4,vice_steps=92,proofs=proofs,method='Existing all-predecessor RAM availability/NZ-death or exact high-load packet, consumed by closed fixed-extent private leaf certificate with complete original source typed/escaped/index facts and native whole-frame origins/encoded intervals. Original app sources/whole typed interfaces/arena settings unchanged. Real source/native/main/renderer/interactiveC64 proofs stronger than size proof; no PRG/RAM/interactivewallclock/competitor improvement claim. Both static/stack examples and all original/prior histories retained.')
checking='--check'in sys.argv
if checking:
 for name,text in outputs.items():assert(out/name).read_text()==text,name
 frozen=json.load(open(destination));assert {k:v for k,v in frozen.items()if k!='sha256'}==record
 for path,h in frozen['sha256'].items():assert sha(path)==h,path
 print('R228 frozen/source/native/host/assembler/VICE audit green',len(frozen['sha256']),'hashes',flush=True)
else:
 for name,text in outputs.items():p=out/name;p.write_text(text);files.add(p)
 record['sha256']={str(p):sha(p)for p in sorted(files)};destination.write_text(json.dumps(record,indent=2)+'\n');print('R228 frozen',len(record['sha256']),'hashes',flush=True)
