"""Freeze R230 against the actual R229 baseline; re-audit before promotion."""
import difflib,json,sys
from pathlib import Path
sys.path.insert(0,'scripts')
from run_call_calibration import sha
from optimization_report import input_digest,load_snapshot,TIMING_MODEL
w=Path('build/opt-after/round230');out=Path('AgentWorking/optimization');destination=out/'round230-self-doubling-affine.json';prior_path=out/'round229-declared-static-affine.json';prior=json.load(open(prior_path))
before=sha(w/'zp64c-before');after=sha(w/'zp64c-after');assert before==prior['compiler_after_sha256']=='c91da60aac33853e4375f08ff200017ba3f55410486581b2e5c2e291953ac6f7';assert after=='32870d840b26de99086f249afbbb085949e3d158a79c86af4fbb4ac7a1d135e1';assert sha('zig-out/bin/zp64c')in(before,after)
names=['compiler-build-evidence.json','source-proof/proof.json','source-proof/binding-proof.json','source-proof/inventory-proof.json','adverse/proof.json','controls.json','vice/proof.json','benchmark-builds.json','benchmark-measurements.json','variants-proof.json']
proofs={};docs={};files={Path(__file__),w/'install.py',prior_path}
for name in names:
 p=w/name;d=json.load(open(p));assert d['status']=='green',name
 for path,h in d.get('sha256',{}).items():assert sha(path)==h,path;files.add(Path(path))
 proofs[name]=dict(path=str(p),sha256=sha(p));docs[name]=d;files.add(p)
assert docs['compiler-build-evidence.json']['binary_sha256']==after
assert not list(Path('src').rglob('*r230*'))
assert '1552/1552 tests passed'in(w/'unit.log').read_text()
assert 'host-emulated 241 language pass, 571 language compile-fail, 9 language runtime-fail, 109 smoke cases'in(w/'host.log').read_text()
assert 'section marker verification passed: 74 fixtures'in(w/'sections.log').read_text()
corpus=[json.load(open(w/'production'/('corpus-'+phase+'.json')))for phase in('before','after')];assert len(corpus[0])==len(corpus[1])==356 and corpus[0].keys()==corpus[1].keys();assert not json.load(open(w/'production/corpus-changes.json'))
for source,b in corpus[1].items():
 a=corpus[0][source];assert a['source_sha256']==b['source_sha256']==sha(source)and a['input_sha256']==b['input_sha256']==input_digest(source);assert a['prg_bytes']==b['prg_bytes']and a.get('cycles')==b.get('cycles')and a['prg_sha256']==b['prg_sha256'];files.add(Path(source))
 for row in(a,b):assert sha(row['artifact'])==row['prg_sha256'];files.update(Path(row['artifact']+suffix)for suffix in('','.asm','.labels','.zpmap.json'))
_,original=load_snapshot(out/'round137-before.jsonl');assert len(original)==321 and all(corpus[1][s]['input_sha256']==r['input_sha256']for s,r in original.items());history=dict(common_exact_inputs=321,size_delta=sum(corpus[1][s]['prg_bytes']-r['prg_bytes']for s,r in original.items()),cycle_delta=sum(corpus[1][s].get('cycles',0)-r.get('cycles',0)for s,r in original.items()));assert history==dict(common_exact_inputs=321,size_delta=-6526,cycle_delta=-121991)
controls=docs['controls.json'];assert controls['source_archive_unchanged']==117 and controls['module_placement_prgs_exact']==103 and controls['module_sidecars_exact']==818 and controls['profiles_exact']==30 and controls['fresh_profile_cases']==7070
profile=json.load(open(w/'after/measurements.json'));assert profile['compiler_sha256']==after and profile['fresh_native_calls']==7070
for row in profile['rows']:
 assert sha(row['artifact'])==row['files']['workload.prg'];files.update(Path(row['artifact']+suffix)for suffix in('','.asm','.labels','.zpmap.json'))
bench=docs['benchmark-measurements.json'];assert len(bench['comparisons'])==4 and sum(r['measurement']['cases']for r in bench['rows'])==2048
changed=bench['comparisons'][0];assert(changed['workload'],changed['abi'])==('affine_sum','static')and changed['prg_bytes']==[1037,1049]and changed['cycles']==[6228096,685056]
assert not changed['regressions']
assert all(r['cycles'][0]==r['cycles'][1]and r['prg_bytes'][0]==r['prg_bytes'][1]and not r['regressions']for r in bench['comparisons'][1:])
for row in bench['rows']:assert row['compiler_sha256']==(before if row['phase']=='before'else after)
native=docs['source-proof/proof.json'];assert native['result']['pairs']==74240 and native['result']['physical_sum_calls_per_phase']==445440 and native['result']['full_parameter_bytes_per_phase']==[2672640,2672640]and native['caller_clobbered_y_differences']==147424
assert docs['source-proof/binding-proof.json']['outside_third_loop_and_unused_word_declaration_exact']and docs['source-proof/binding-proof.json']['all_prior_retained_allocation_sizes_exact']and docs['source-proof/binding-proof.json']['new_unread_temporary_allocation_bytes']==2
assert len(docs['adverse/proof.json']['source_controls'])==7 and docs['adverse/proof.json']['native_fault_rejected'];vice=docs['vice/proof.json'];assert vice['source_cases']==43 and vice['steps']==8 and len(vice['rows'])==4
variants=docs['variants-proof.json'];assert variants['full_program_pairs']==222720 and [r['doublings']for r in variants['rows']]==[1,3,15]
assert all(r['result']['physical_sum_calls_per_phase']==445440 and r['result']['full_parameter_bytes_per_phase']==[2672640,2672640]for r in variants['rows'])
archives=prior['source_archive'];assert len(archives)==117
for row in archives:assert sha(row['source'])==sha(row['archived_source'])==row['sha256']and input_digest(row['source'])==row['input_sha256'];files.update((Path(row['source']),Path(row['archived_source'])))
outputs={};patch='';old_build=json.load(open('build/opt-after/round229/compiler-build-evidence.json'))
paths=[Path('src/codegen/tass64/affine_reduction.zig'),Path('src/affine_reduction_tests.zig')]
assert {p for p,h in docs['compiler-build-evidence.json']['sha256'].items()if old_build['sha256'].get(p)!=h}==set(map(str,paths))
for source in paths:
 baseline=w/'pre-source'/source.name;assert sha(baseline)==old_build['sha256'][str(source)];outputs['round230-code-'+source.name]=source.read_text();patch+=''.join(difflib.unified_diff(baseline.read_text().splitlines(keepends=True),source.read_text().splitlines(keepends=True),fromfile='a/'+str(source),tofile='b/'+str(source)));files.add(source)
outputs['round230-implementation.patch']=patch
for name,source in [('design',Path('AgentWorking/SELF_DOUBLING_AFFINE_DESIGN_R230.md')),('next-plan',Path('AgentWorking/NEXT_FEATURE_PLAN.md'))]:outputs['round230-'+name+'.md']=source.read_text();files.add(source)
for p in [w/'record.py',w/'install.py',w/'adverse.py',w/'vice.py',w/'benchmark_measure.py',w/'source-proof/inventory.py',w/'source-proof/inventory.zig',w/'source-proof/bind.py',w/'source-proof/compare.cpp',w/'source-proof/record.py',w/'variants.py']:
 outputs['round230-audit-'+('source-proof-'if p.parent.name=='source-proof'else'')+p.name]=p.read_text()
for phase,rows in zip(('before','after'),corpus):
 meta=dict(format='zeropage-optimization-v1',round=230,phase=phase,compiler_sha256=before if phase=='before'else after,timing_model=TIMING_MODEL);outputs['round230-'+phase+'.jsonl']='\n'.join(json.dumps(row,sort_keys=True)for row in[meta,*[rows[s]for s in sorted(rows)]])+'\n'
outputs['round230-profile-builds.json']=json.dumps(profile['rows'],indent=2)+'\n';outputs['round230-paired-benchmark-measurements.json']=json.dumps(bench,indent=2)+'\n'
for p in w.rglob('*'):
 if p.is_file()and p.name not in('installation.json','record.log','audit.log','install.log')and'installed-smoke'not in p.parts and'__pycache__'not in p.parts:files.add(p)
files.update(p for p in Path('src').rglob('*')if p.is_file()and p.suffix in('.zig','.asm'));files.update(Path(p)for p in('AgentWorking/LEARNINGS.md','AgentWorking/SESSION_NOTES.md','AgentWorking/OPTIMIZATION_FINDINGS.md','docs/abi.md','docs/language.md','examples/benchmarks/loops/README.md','../zeropage-tooling/bin/zig','../zeropage-tooling/bin/64tass','build/opt-after/round137/libc-sdk26.txt','build/opt-after/round151/calibration-peddle-built.dylib','build/opt-after/round228/word_packet.zp64','build/opt-after/round228/word_packet-after.prg'))
record=dict(status='green',round=230,compiler_before_sha256=before,compiler_after_sha256=after,prior_optimization_record=str(prior_path),corpus_exact_inputs=356,corpus_exact_images=356,corpus_host_metrics_exact=350,corpus_prg_byte_delta=0,corpus_host_cycle_delta=0,original321_history=history,complete_applications_exact=controls['additional_applications'],profiles=30,fresh_candidate_profile_cases=7070,paired_static_stack_sources=4,paired_benchmark_executions=2048,paired_benchmark_comparisons=bench['comparisons'],source_archives_unchanged=117,source_archive=archives,module_placement_prgs_exact=103,module_sidecars_exact=818,native_proof=native,additional_doubling_controls=variants,total_native_pairs=296960,physical_calls_per_phase=1781760,full_parameter_bytes_per_phase=10690560,source_decline_checks=7,native_fault_checks=1,zig_tests=1552,section_roundtrips=74,vice_runs=4,vice_source_cases=43,vice_steps=8,proofs=proofs,method='Original iteration-local word initialization and1..15full self-doublings reach shared affine native/closed recipes under complete source/control/storage/observer/image/growth proofs. Full interfaces/cells/real calls/source types remain; temporary lifetime ends inside loop. Static additions1037to1049B/6228096to685056cy, with12B loaded growth including2B retained working temporary, no current grid regressions. Both ABI pairs/full values measured. Original/prior/additive histories retained; actual full source/native/ordered hardware/host/VICE proof. Extra1/3/15doubling sources are behavior controls, not rewritten performance examples. No new whole-app or competitor gain, no pure-call-overhead claim.')
if '--check'in sys.argv:
 for name,text in outputs.items():assert(out/name).read_text()==text,name
 frozen=json.load(open(destination));assert{k:v for k,v in frozen.items()if k!='sha256'}==record
 for path,h in frozen['sha256'].items():assert sha(path)==h,path
 print('R230 frozen/source/native/host/assembler/VICE audit green',len(frozen['sha256']),'hashes',flush=True)
else:
 for name,text in outputs.items():p=out/name;p.write_text(text);files.add(p)
 record['sha256']={str(p):sha(p)for p in sorted(files)};destination.write_text(json.dumps(record,indent=2)+'\n');print('R230 frozen',len(record['sha256']),'hashes',flush=True)
