"""Freeze R213 measured stack work, exact controls and original/prior histories."""
import difflib,json,sys
from pathlib import Path
sys.path.insert(0,'scripts');from optimization_report import digest,input_digest,load_snapshot,TIMING_MODEL
w=Path('build/opt-after/round213');out=Path('AgentWorking/optimization');oldpath=out/'round212-closed-word-recurrence.json';old=json.loads(oldpath.read_text());outputs={};files=[Path(__file__),oldpath,Path('AgentWorking/STACK_REGISTER_PACKETS_DESIGN_R213.md')];compilers=[digest(w/('zp64c-'+p))for p in('before','after')];assert compilers[0]==old['compiler_after_sha256'];files.extend(w/('zp64c-'+p)for p in('before','after','a','b','ab','c','combined','pre-test-isolation'))
_,prior=load_snapshot(out/'round212-after.jsonl');before=json.loads((w/'production/corpus-before.json').read_text());after=json.loads((w/'production/corpus-after.json').read_text());proto=json.loads((w/'host-combined/corpus-after.json').read_text());assert before==prior and len(before)==len(after)==len(proto)==348 and before.keys()==after.keys()==proto.keys();assert all(r['input_sha256']==after[s]['input_sha256']and r['source_sha256']==after[s]['source_sha256']for s,r in before.items());changes=json.loads((w/'production/corpus-changes.json').read_text());assert len(changes)==9 and sum(r['bytes']for r in changes.values())==-32 and sum(r['cycles']for r in changes.values())==-4906;bindings=[]
def bind(a,b,source):
 for ext in('','.asm','.labels'):assert Path(str(a)+ext).read_bytes()==Path(str(b)+ext).read_bytes(),(a,b,ext)
 maps=[json.loads(Path(str(p)+'.zpmap.json').read_text())for p in(a,b)]
 for m in maps:m['prg'].pop('path')
 assert maps[0]==maps[1];bindings.append(dict(source=source,prototype=str(a),production=str(b),prg_sha256=digest(b)));files.extend(Path(str(p)+ext)for p in(a,b)for ext in('','.asm','.labels','.zpmap.json'))
for s in after:bind(proto[s]['artifact'],after[s]['artifact'],s)
prebindings=json.loads((w/'production/bindings.json').read_text());assert prebindings['compiler_sha256']==compilers[1]and len(prebindings['rows'])==24
for r in prebindings['rows']:bind(r['prototype'],r['production'],r['source'])
assert len(bindings)==372
current=json.loads((w/'production/current-compiler-bindings.json').read_text());assert current['compiler_sha256']==compilers[1]and len(current['rows'])==348;files.append(w/'production/current-compiler-bindings.json')
for r in current['rows']:assert digest(r['current_artifact'])==r['prg_sha256']
builds=json.loads((w/'production/profile-builds.json').read_text());metricpath=w/'production/profile-measurements.json';measured=json.loads(metricpath.read_text());metrics={(m['compiler'],m['workload']):m for m in measured['changed']};assert len(builds)==24 and measured['fresh_native_calls']==1382 and measured['unchanged_exact_profiles']==18;matrices=[]
expected={('zeropage-stack','leaf'):(254,1416967,13,6),('zeropage-default-stack','leaf'):(254,1416967,13,6),('zeropage-stack','nested'):(359,2936951,13,8),('zeropage-default-stack','nested'):(359,2936951,13,8),('zeropage-xor-stack','xor'):(370,2552428,20,10),('zeropage-byte-stack','byte_nested'):(353,2715768,15,8)}
for matrix in old['matrices']:
 rows=[]
 for prev in matrix['rows']:
  key=prev['compiler'],prev['workload'];r=next(r for r in builds if(r['compiler'],r['workload'])==key);assert r['compiler_sha256']==compilers[1]and r['source_sha256']==digest(r['source']);assert Path(r['reference_artifact']).stat().st_size==prev['prg_bytes'][1];size,cycles,ram,hw,foot=prev['prg_bytes'][1],prev['cycles'][1],prev['working_ram'][1],prev['hardware_peak'][1],prev['footprints'][1];files.extend(Path(str(p)+ext)for p in(r['reference_artifact'],r['artifact'])for ext in('','.asm','.labels','.zpmap.json'))
  if key in metrics:
   m=metrics[key];assert m['prg_sha256']==digest(r['artifact'])and m['cases']==prev['cases'];size2=m['footprint']['prg_bytes'];cycles2=m['metrics']['cycles'];ram2=m['footprint']['linker']['resident_working_bytes'];hw2=m['metrics']['peak_hardware_stack_additional_bytes'];foot2=m['footprint'];assert(size2,cycles2,ram2,hw2)==expected[key];assert ram2==ram and hw2==hw
   for f in('software_stack','software_stack_timed_write_ranges','software_stack_written_high_water','total_distinct_zp_bytes','startup_zp_bytes','teardown_zp_bytes','timed_zp_bytes','mmio_bytes_touched','cpu_port_bytes_touched'):assert foot[f]==foot2[f],f
   contract=dict(exact=False,complete_original_source_values_and_frame_layout=True,raw_physical_call_return_and_packet_endpoints=True,source_publications_and_actual_memory_events_retained=True)
  else:
   for ext in('','.asm','.labels'):assert Path(r['reference_artifact']+ext).read_bytes()==Path(r['artifact']+ext).read_bytes()
   size2,cycles2,ram2,hw2,foot2=size,cycles,ram,hw,foot;contract=dict(exact=True)
  rows.append(dict(compiler=key[0],workload=key[1],cases=prev['cases'],prg_bytes=[size,size2],cycles=[cycles,cycles2],working_ram=[ram,ram2],hardware_peak=[hw,hw2],footprints=[foot,foot2],contract=contract,timing_evidence='1382 changed production calls fresh; all before and18 exact after timings transfer only through exact saved images.'))
 matrices.append(dict(profile=matrix['profile'],rows=rows))
assert sum(r['prg_bytes'][1]-r['prg_bytes'][0]for m in matrices for r in m['rows'])==-11
assert sum(r['cycles'][1]-r['cycles'][0]for m in matrices for r in m['rows'])==-557631
proofs={}
for rel in('census/proof.json','primitive/proof.json','proof/inventory-proof.json','proof/certificates.json','proof/type-proof.json','proof/source-proof.json','proof/adverse/proof.json','impact/proof.json','vice-original-bodies/proof.json'):
 path=w/rel;d=json.loads(path.read_text());assert d['status']=='green'
 for p,h in d['sha256'].items():assert digest(p)==h,p;files.append(Path(p))
 files.append(path);proofs[rel]=dict(path=str(path),sha256=digest(path),status='green')
assert json.loads((w/'proof/source-proof.json').read_text())['pairs']==479232
assert json.loads((w/'primitive/proof.json').read_text())['pairs']==15597568
assert len(json.loads((w/'proof/certificates.json').read_text())['rows'])==6
assert json.loads((w/'proof/adverse/proof.json').read_text())['negative_checks']==12
assert len(json.loads((w/'proof/type-proof.json').read_text())['negative_checks'])==7
impact=json.loads((w/'impact/proof.json').read_text());assert impact['paired_native_traces']==78 and impact['per_case_checks']==1382 and not impact['regressions']
vice=json.loads((w/'vice-original-bodies/proof.json').read_text());assert vice['source_cases']==56 and vice['steps']==16
assert'1468/1468 tests passed'in(w/'gates.log').read_text()and'Ran 14 tests'in(w/'gates.log').read_text()and'Ran 4 tests'in(w/'gates.log').read_text();assert'74 fixtures'in(w/'sections-run.log').read_text()
for p in(w/'production/host.log',w/'host-combined/host.log'):assert p.read_text().splitlines()[-1]=='host-emulated 233 language pass, 571 language compile-fail, 9 language runtime-fail, 109 smoke cases'
controls=json.loads((out/'round38-corpus-invariants.json').read_text())['saved_control_sources'];assert len(controls)==103 and all(before[s]['prg_sha256']==after[s]['prg_sha256']for s in controls);base=Path('build/opt-after/round137/after-cwd/build/emu');sidecars=[]
for p in sorted(base.rglob('*')):
 if p.is_file()and('.zpmod'in p.name or p.suffix.lower()=='.d64'):
  current_path=Path('build/emu')/p.relative_to(base);assert p.read_bytes()==current_path.read_bytes();sidecars.append(str(p.relative_to(base)));files.extend((p,current_path))
assert len(sidecars)==818
sources=[]
for row in old['source_archive']:
 assert digest(row['source'])==row['sha256']and input_digest(row['source'])==row['input_sha256'];name='round213-source-'+row['name']+'.zp64';outputs[name]=Path(row['source']).read_text();sources.append(dict(row,archived_source=str(out/name)));files.append(Path(row['source']))
assert len(sources)==98
patch=''
for name in('pipeline.zig','stack_register_packets.zig','stack_byte_bias.zig','backend_tests.zig'):
 p=Path('src/codegen/tass64')/name;outputs['round213-code-'+name]=p.read_text();files.append(p);baseline=w/(name[:-4]+'-before.zig');previous=baseline.read_text()if baseline.exists()else'';patch+=''.join(difflib.unified_diff(previous.splitlines(keepends=True),p.read_text().splitlines(keepends=True),fromfile='a/'+str(p),tofile='b/'+str(p)))
 if baseline.exists():files.append(baseline)
components=[]
for stage in('a','b','ab','c','combined'):
 p=w/('stage-'+stage)/'profile-builds.json';q=w/('stage-'+stage)/'profile-measurements.json';b=json.loads(p.read_text());v=json.loads(q.read_text());assert len(b)==24;components.append(dict(stage=stage,compiler_sha256=digest(w/('zp64c-'+stage)),changed=len(v['changed']),rows=[dict(compiler=r['compiler'],workload=r['workload'],prg_bytes=r['footprint']['prg_bytes'],cycles=r['metrics']['cycles'],working_ram=r['footprint']['linker']['resident_working_bytes'])for r in v['changed']]));files.extend((p,q))
 for r in b:files.extend(Path(r['artifact']+ext)for ext in('','.asm','.labels','.zpmap.json'))
for directory,prefix in[(w,''),(w/'proof','proof-'),(w/'primitive','primitive-')]:
 for pattern in('*.py','*.cpp','*.zig'):
  for p in sorted(directory.glob(pattern)):files.append(p);outputs['round213-'+prefix+p.name]=p.read_text()
for rel in('gates.log','cli.log','format.log','format-bias.log','format-bias-zero.log','format-backend-test.log','sections-run.log','sections.log','section-check.sh','host-combined/host.log','host-combined/corpus-after.json','production/host.log','production/corpus-before.json','production/corpus-after.json','production/corpus-changes.json','production/profile-builds.json','production/profile-measurements.json','production/bindings.json','profile-per-case-tradeoffs.json','impact.log','vice-original-bodies.log','pipeline-before.zig','unit-red.log','unit-green.log','unit-bias.log','unit-bridge.log','proof/run.log','proof/adverse.log','primitive/run.log','primitive/generator.log','prog8-asm-reference.txt','current-bindings.log'):files.append(w/rel)
_,original=load_snapshot(out/'round137-before.jsonl');assert len(original)==321 and original.keys()<=after.keys()and all(a['input_sha256']==after[s]['input_sha256']for s,a in original.items());overall=dict(common_exact_input_artifacts=321,size_delta=sum(after[s]['prg_bytes']-a['prg_bytes']for s,a in original.items()),cycles_delta=sum(after[s].get('cycles',0)-a.get('cycles',0)for s,a in original.items()));assert overall==dict(common_exact_input_artifacts=321,size_delta=-6142,cycles_delta=-106181)
files.extend(p for p in (w/'temporary').rglob('*')if p.is_file())
files.extend(Path(n)for n in('../zeropage-tooling/bin/zig','../zeropage-tooling/bin/64tass','build/opt-after/round137/libc-sdk26.txt'))
files.extend(p for p in Path('third_party/peddle').rglob('*')if p.is_file()and p.suffix in('.cpp','.h','.hpp'));files.extend(Path(n)for n in('docs/abi.md','docs/memory-model.md','docs/language.md','../sidetris-compiler-comparison/tools/oscar64/oscar64/NativeCodeGenerator.cpp','../sidetris-compiler-comparison/tools/prog8c-12.3.5-all.jar'))
report=dict(status='green',compiler_before_sha256=compilers[0],compiler_after_sha256=compilers[1],prior_record=str(oldpath),paired_corpus=348,changed=changes,corpus_byte_delta=-32,corpus_cycle_delta=-4906,matrices=matrices,profiles_total=24,profiles_changed=6,profiles_unchanged=18,profile_prg_bytes_delta_sum=-11,profile_cycles_delta_sum=-557631,profile_working_ram_delta_sum=0,fresh_profile_calls_after=1382,total_profile_protocol_cases_per_compiler=5656,components=components,fresh_source_native_abi_pairs=479232,fresh_backend_pairs=15597568,source_edit_certificates=6,independent_adverse_checks=19,independent_opcode_page_replays=78,per_case_deltas=1382,per_case_regressions=0,vice_source_cases=56,vice_steps=16,prototype_production_bindings=bindings,module_placement_prgs_equal=103,module_sidecars_equal=818,source_archive=sources,combined_rounds137_213=overall,proofs=proofs,method='Three complementary private software-stack register rules: dead X/Y stages literal frame/pointer stores while returned A remains actual; INY/STX stages actual high X without TXA when old A dies; widened-byte bias materializes high0..8 from real low carry, retaining complete original AX/types and live C/V/NZ/Y with actual instructions. Source-aware demands and closed rewritten entries; frame allocations/capacity/link/overflow/call/source policies retained,32B resident growth cap and worst-case cycle check. Exact source/packet raw CPU, typed source values, actual data identities/ordered IO/memory and live return stack events; only exact certified removed spill and documented free current-SP idle reads can differ. No CPU shadow input or public ABI mask. Source D-clear; backend full C/D/I/V/invalidBCD plus full-P supplements use derived remaining registers/four SPs, not all-state Cartesian proof. Six stack profiles improve with leaf/XOR+1B tradeoff;18 exact static/stack controls;1382 fresh cases/no regression. Nine golden corpus gains include retained mixed conventions and new R212 stack fixture.1468Zig/14report/4protocol/74sections/full prototype+production host;56VICEcases/16steps on exact original native bodies with an external assembler harness.372 prototype/production emissions plus348 final-binary corpus bindings after test-only/debug-source changes;98 original first-class/refactor source archives,103modulePRGs/818sidecars exact. Original321 sinceR137 saves6142B/106181cy, separately from calling profiles. No competitor refresh.',sha256={str(p):digest(p)for p in files})
outputs['round213-stack-register-packets.json']=json.dumps(report,indent=2)+'\n';outputs['round213-implementation.patch']=patch
for phase,rows in(('before',before),('after',after)):
 meta=dict(format='zeropage-optimization-v1',round=213,phase=phase,compiler_sha256=compilers[phase=='after'],timing_model=TIMING_MODEL);outputs['round213-'+phase+'.jsonl']='\n'.join(json.dumps(r,sort_keys=True)for r in[meta,*[rows[s]for s in sorted(rows)]])+'\n'
if '--check'in sys.argv:
 for name,data in outputs.items():assert(out/name).read_text()==data,name
 print('R213 exact replay green',len(report['sha256']),'hashes',len(bindings),'emissions',len(sources),'original archives')
else:
 for name,data in outputs.items():(out/name).write_text(data)
 print('R213 frozen',len(report['sha256']),'hashes',len(bindings),'emissions',len(sources),'original archives')
