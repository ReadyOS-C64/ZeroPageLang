"""Audit/freeze R212 complete evidence with original and exact prior histories."""
import difflib,json,sys
from pathlib import Path
sys.path.insert(0,'scripts');from optimization_report import digest,input_digest,load_snapshot,TIMING_MODEL
w=Path('build/opt-after/round212');out=Path('AgentWorking/optimization');oldpath=out/'round211-carry-scalar-selection.json';old=json.loads(oldpath.read_text());outputs={};files=[Path(__file__),oldpath,Path('AgentWorking/LOOP_RECURRENCE_DESIGN_R212.md')];compilers=[digest(w/('zp64c-'+p))for p in('before','after')];assert compilers[0]==old['compiler_after_sha256'];files.extend(w/('zp64c-'+p)for p in('before','after','prototype'))
_,prior=load_snapshot(out/'round211-after.jsonl');before=json.loads((w/'production/corpus-before.json').read_text());after=json.loads((w/'production/corpus-after.json').read_text());proto=json.loads((w/'host-prototype/corpus-after.json').read_text());assert before==prior and len(before)==345 and len(after)==348 and proto.keys()==after.keys();assert all(all(a[k]==after[s][k]for k in('prg_sha256','prg_bytes','input_sha256','cycles')if k in a)for s,a in before.items());assert json.loads((w/'production/corpus-changes.json').read_text())=={};bindings=[]
def bind(a,b,source):
 for ext in('','.asm','.labels'):assert Path(str(a)+ext).read_bytes()==Path(str(b)+ext).read_bytes(),(a,b,ext)
 maps=[json.loads(Path(str(p)+'.zpmap.json').read_text())for p in(a,b)]
 for m in maps:m['prg'].pop('path')
 assert maps[0]==maps[1];bindings.append(dict(source=source,prototype=str(a),production=str(b),prg_sha256=digest(b)));files.extend(Path(str(p)+ext)for p in(a,b)for ext in('','.asm','.labels','.zpmap.json'))
for s in after:bind(proto[s]['artifact'],after[s]['artifact'],s)
prebindings=json.loads((w/'production/bindings.json').read_text());assert prebindings['compiler_sha256']==compilers[1]and len(prebindings['rows'])==59
for r in prebindings['rows']:bind(r['prototype'],r['production'],r['source'])
assert len(bindings)==407
current=json.loads((w/'production/current-compiler-bindings.json').read_text());assert current['compiler_sha256']==compilers[1]and len(current['rows'])==348;files.append(w/'production/current-compiler-bindings.json')
for r in current['rows']:assert digest(r['current_artifact'])==r['prg_sha256']
builds=json.loads((w/'production/profile-builds.json').read_text());metricpath=w/'production/profile-measurements.json';measured=json.loads(metricpath.read_text());metrics={(m['compiler'],m['workload']):m for m in measured['changed']};assert len(builds)==24 and measured['fresh_native_calls']==450 and measured['unchanged_exact_profiles']==22;matrices=[]
for matrix in old['matrices']:
 rows=[]
 for prev in matrix['rows']:
  key=prev['compiler'],prev['workload'];r=next(r for r in builds if(r['compiler'],r['workload'])==key);assert r['compiler_sha256']==compilers[1]and r['source_sha256']==digest(r['source']);assert Path(r['reference_artifact']).stat().st_size==prev['prg_bytes'][1];pbytes=prev['prg_bytes'][1];cycles=prev['cycles'][1];ram=prev['working_ram'][1];hw=prev['hardware_peak'][1];foot=prev['footprints'][1];files.extend(Path(str(p)+ext)for p in(r['reference_artifact'],r['artifact'])for ext in('','.asm','.labels','.zpmap.json'))
  if key in metrics:
   m=metrics[key];assert m['prg_sha256']==digest(r['artifact'])and m['cases']==225;pbytes2=m['footprint']['prg_bytes'];cycles2=m['metrics']['cycles'];ram2=m['footprint']['linker']['resident_working_bytes'];hw2=m['metrics']['peak_hardware_stack_additional_bytes'];foot2=m['footprint'];expected=(263,74211,13,4)if key[0]=='zeropage-static'else(249,70611,13,4);assert(pbytes2,cycles2,ram2,hw2)==expected
   for f in('software_stack','software_stack_timed_write_ranges','software_stack_written_high_water','total_distinct_zp_bytes','startup_zp_bytes','teardown_zp_bytes','timed_zp_bytes','mmio_bytes_touched','cpu_port_bytes_touched'):assert foot[f]==foot2[f],f
   contract=dict(exact=False,original_complete_types_and_source_policies=True,private_intermediates_unavailable_in_replacement=True,final_state_and_counter_real_ram=True,raw_physical_return_abi_preserved=True)
  else:
   for ext in('','.asm','.labels'):assert Path(r['reference_artifact']+ext).read_bytes()==Path(r['artifact']+ext).read_bytes()
   pbytes2,cycles2,ram2,hw2,foot2=pbytes,cycles,ram,hw,foot;contract=dict(exact=True)
  rows.append(dict(compiler=key[0],workload=key[1],cases=prev['cases'],prg_bytes=[pbytes,pbytes2],cycles=[cycles,cycles2],working_ram=[ram,ram2],hardware_peak=[hw,hw2],footprints=[foot,foot2],contract=contract,timing_evidence='450 changed production calls fresh; all before and22 exact after profile timings transfer through exact saved image identities.'))
 matrices.append(dict(profile=matrix['profile'],rows=rows))
proofs={}
for rel in('proof/inventory-proof.json','proof/source-edit-proof.json','proof/adverse/proof.json','abi/proof.json','families/proof.json','fixture-pairs/proof.json','impact/proof.json','vice/proof.json'):
 path=w/rel;d=json.loads(path.read_text());assert d['status']=='green'
 for p,h in d['sha256'].items():assert digest(p)==h,p;files.append(Path(p))
 files.append(path);proofs[rel]=dict(path=str(path),sha256=digest(path),status='green')
assert json.loads((w/'abi/proof.json').read_text())['pairs']==348160
assert len(json.loads((w/'proof/source-edit-proof.json').read_text())['rows'])==37
assert json.loads((w/'proof/adverse/proof.json').read_text())['negative_checks']==13
assert json.loads((w/'families/proof.json').read_text())['source_checks']==630
assert json.loads((w/'impact/proof.json').read_text())['paired_native_traces']==26
assert json.loads((w/'vice/proof.json').read_text())['source_cases']==21
assert'1456/1456 tests passed'in(w/'gates.log').read_text()and'Ran 14 tests'in(w/'gates.log').read_text()and'Ran 4 tests'in(w/'gates.log').read_text();assert'74 fixtures'in(w/'sections-run.log').read_text()
for p in(w/'production/host.log',w/'host-full.log'):assert p.read_text().splitlines()[-1]=='host-emulated 233 language pass, 571 language compile-fail, 9 language runtime-fail, 109 smoke cases'
controls=json.loads((out/'round38-corpus-invariants.json').read_text())['saved_control_sources'];assert len(controls)==103 and all(before[s]['prg_sha256']==after[s]['prg_sha256']for s in controls);base=Path('build/opt-after/round137/after-cwd/build/emu');sidecars=[]
for p in sorted(base.rglob('*')):
 if p.is_file()and('.zpmod'in p.name or p.suffix.lower()=='.d64'):
  current=Path('build/emu')/p.relative_to(base);assert p.read_bytes()==current.read_bytes();sidecars.append(str(p.relative_to(base)));files.extend((p,current))
assert len(sidecars)==818
sources=[]
for row in old['source_archive']:
 assert digest(row['source'])==row['sha256']and input_digest(row['source'])==row['input_sha256'];name='round212-source-'+row['name']+'.zp64';outputs[name]=Path(row['source']).read_text();sources.append(dict(row,archived_source=str(out/name)));files.append(Path(row['source']))
assert len(sources)==98
for source in sorted(set(after)-set(before)):
 files.append(Path(source));outputs['round212-added-'+Path(source).name]=Path(source).read_text()
patch=''
for name in('pipeline.zig','closed_word_recurrence.zig','loop_recurrence.zig','private_function_pruning.zig','cfg_dead_values.zig'):
 p=Path('src/codegen/tass64')/name;outputs['round212-code-'+name]=p.read_text();files.append(p);baseline=w/'pipeline-before.zig'if name=='pipeline.zig'else out/('round211-code-'+name);previous=baseline.read_text()if baseline.exists()else'';patch+=''.join(difflib.unified_diff(previous.splitlines(keepends=True),p.read_text().splitlines(keepends=True),fromfile='a/'+str(p),tofile='b/'+str(p)))
for p in sorted(Path('src/codegen/tass64/testdata').glob('closed_word_recurrence*.asm')):files.append(p);outputs['round212-testdata-'+p.name]=p.read_text()
for directory,prefix in[(w,''),(w/'proof','proof-'),(w/'abi','abi-'),(w/'proof/adverse','adverse-')]:
 for pattern in('*.py','*.cpp'):
  for p in sorted(directory.glob(pattern)):files.append(p);outputs['round212-'+prefix+p.name]=p.read_text()
for rel in('gates.log','cli.log','format-production.log','format-test-fix.log','sections-run.log','sections.log','section-check.sh','host-full.log','production/host.log','production/corpus-before.json','production/corpus-after.json','production/corpus-changes.json','production/profile-builds.json','production/profile-measurements.json','production/bindings.json','profile-per-case-tradeoffs.json','impact.log','vice.log','fixture-pairs.log','pipeline-before.zig','unit-machine-hardening.log','unit-summary.log','unit-pruning.log','algebra/proof.cpp','algebra/proof','algebra/run.log'):files.append(w/rel)
_,original=load_snapshot(out/'round137-before.jsonl');assert len(original)==321 and original.keys()<=after.keys()and all(a['input_sha256']==after[s]['input_sha256']for s,a in original.items());overall=dict(common_exact_input_artifacts=321,size_delta=sum(after[s]['prg_bytes']-a['prg_bytes']for s,a in original.items()),cycles_delta=sum(after[s].get('cycles',0)-a.get('cycles',0)for s,a in original.items()));assert overall==dict(common_exact_input_artifacts=321,size_delta=-6127,cycles_delta=-105128)
for p in (w/'algebra').iterdir():
 if p.is_file():files.append(p)
files.extend(p for p in (w/'temporary').rglob('*')if p.is_file())
files.extend(p for p in Path('third_party/peddle').rglob('*')if p.is_file()and p.suffix in('.cpp','.h','.hpp'));files.append(w/'next-opportunity-census.json');outputs['round212-next-opportunity-census.json']=(w/'next-opportunity-census.json').read_text()
files.extend(Path(n)for n in('docs/abi.md','docs/memory-model.md','docs/language.md'))
report=dict(status='green',compiler_before_sha256=compilers[0],compiler_after_sha256=compilers[1],prior_record=str(oldpath),paired_existing_corpus=345,total_corpus=348,changed_existing_corpus=0,corpus_byte_delta=0,corpus_cycle_delta=0,matrices=matrices,profiles_total=24,profiles_changed=2,profiles_unchanged=22,profile_prg_bytes_delta_sum=18,profile_cycles_delta_sum=-3251732,profile_working_ram_delta_sum=-8,fresh_profile_calls_after=450,total_profile_protocol_cases_per_compiler=5656,fresh_source_native_abi_pairs=348160,source_algebra_grid_cases=1644167168,source_edit_certificates=37,generated_family_assertions=630,added_fixture_assertions=54,independent_adverse_checks=13,independent_opcode_page_replays=26,per_case_deltas=450,primary_count1_regressions=dict(cases=16,cycles=12),vice_source_cases=21,vice_steps=6,prototype_production_bindings=bindings,module_placement_prgs_equal=103,module_sidecars_equal=818,source_archive=sources,combined_rounds137_212=overall,proofs=proofs,method='Source-proved closed pure u16 recurrence; target-specific constant-factor byte arithmetic, count>=16 modular zero, explicit Y preservation/result proof and actual counter/state restoration. Bounded source/native expansion; typed private orphan CODE/FRAME pruning after full reference/alias closure;32B resident growth cap. Original source types/mutability/first-class regions/callconv/ZP policies retained. Raw physical return and real source iteration/endpoint/operand/stack checks; private intermediate values explicitly unavailable in replacement, not fabricated. D-clear binary source domain; not arbitrary decimal-mode equivalence. Peddle PLA direct-memory reads checked at instruction boundaries; actual JSR/RTS/PHA/PLA/live SP audited; NMOS branch-page/RTS prefetch effects explicit. Two static nested profiles improve95.0%/96.3% aggregate cycles;primary+24PRG/−2working anddefault−6PRG/−6working;hardware4→4/6→4;16primarycount1 cases+12cy;22exact static/stack controls. New static runtime fixture987→947B/77919→2817cy;stack/scalar exact controls.1456Zig/14report/4protocol/74sections,full prototype/production host233/571/9/109,21normalIRQVICEcases.407 exact prototype/production emissions,98 original source/refactor archives,103modulePRGs/818sidecars exact. No competitor refresh; original321 corpus history unchanged this round.',sha256={str(p):digest(p)for p in files})
outputs['round212-closed-word-recurrence.json']=json.dumps(report,indent=2)+'\n';outputs['round212-implementation.patch']=patch
for phase,rows in(('before',before),('after',after)):
 meta=dict(format='zeropage-optimization-v1',round=212,phase=phase,compiler_sha256=compilers[phase=='after'],timing_model=TIMING_MODEL);outputs['round212-'+phase+'.jsonl']='\n'.join(json.dumps(r,sort_keys=True)for r in[meta,*[rows[s]for s in sorted(rows)]])+'\n'
if '--check'in sys.argv:
 for name,data in outputs.items():assert(out/name).read_text()==data,name
 print('R212 exact replay green',len(report['sha256']),'hashes',len(bindings),'emissions',len(sources),'original archives')
else:
 for name,data in outputs.items():(out/name).write_text(data)
 print('R212 frozen',len(report['sha256']),'hashes',len(bindings),'emissions',len(sources),'original archives')
