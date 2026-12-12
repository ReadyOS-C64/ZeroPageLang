"""Freeze extra callee low-save coalescing against R209 and original corpus."""
import difflib,json,sys
from pathlib import Path
sys.path.insert(0,'scripts');from optimization_report import digest,input_digest,load_snapshot,compare,TIMING_MODEL
from contracts import verify
w=Path('build/opt-after/round210');out=Path('AgentWorking/optimization');oldpath=out/'round209-readonly-argument-loads.json';old=json.loads(oldpath.read_text());outputs={};files=[Path(__file__),w/'contracts.py',oldpath];compiler=[digest(w/('zp64c-'+s))for s in('before','after')];assert compiler==['14d4fa2500dd6982abf733dd6f18ffd25278c85487e5ca89bf0d4e717d66e7c9','8c5819fb37b3003618a3e596d22188fcd5affe3012bda01a8f1732bd8bfd8121'];files.extend(w/('zp64c-'+s)for s in('before','after','prototype'))
_,prior=load_snapshot(out/'round209-after.jsonl');before=json.loads((w/'production/corpus-before.json').read_text());after=json.loads((w/'production/corpus-after.json').read_text());changes=json.loads((w/'production/corpus-changes.json').read_text());assert before==prior and len(after)==345 and not changes;bindings=[];contracts={};probecorpus=json.loads(Path('build/opt-after/round209/probe/corpus-after.json').read_text());files.append(Path('build/opt-after/round209/zp64c-prototype'))
def bind(source,a,b):
 for ext in('','.asm','.labels'):
  x,y=Path(a+ext),Path(b+ext);assert x.read_bytes()==y.read_bytes(),(source,ext);files.extend([x,y])
 maps=[]
 for path in(a,b):
  p=Path(path+'.zpmap.json');m=json.loads(p.read_text());m['prg'].pop('path');maps.append(m);files.append(p)
 assert maps[0]==maps[1];bindings.append(dict(source=source,prototype=a,production=b,kind='cached R209 prototype corpus, separately exact against current before/after'if'round209/'in a else'fresh R210 prototype profile',prg_sha256=digest(b)))
for source,a in before.items():
 b=after[source];assert a['source_sha256']==b['source_sha256']==digest(source)and a['input_sha256']==b['input_sha256']==input_digest(source);assert a.get('cycles')==b.get('cycles')and a.get('instructions')==b.get('instructions')and a.get('intercepted_calls')==b.get('intercepted_calls');contracts[source]=verify(a['artifact'],b['artifact']);assert contracts[source]['exact'];assert a.get('software_stack_written')==b.get('software_stack_written')and a.get('software_stack_capacity')==b.get('software_stack_capacity')
 for r in(a,b):
  assert digest(r['artifact'])==r['prg_sha256'];files.extend(Path(r['artifact']+ext)for ext in('','.asm','.labels','.zpmap.json'))
 bind(source,probecorpus[source]['artifact'],b['artifact'])
profiles=json.loads((w/'production/profile-builds.json').read_text());measure=json.loads((w/'production/profile-measurements.json').read_text());metrics={(r['compiler'],r['workload']):r for r in measure['changed']};probes={(r['compiler'],r['workload']):r for r in json.loads((w/'probe/profile-builds.json').read_text())};assert len(profiles)==24 and len(metrics)==1 and measure['fresh_native_calls']==225 and measure['unchanged_exact_profiles']==23;matrices=[];cases=0
for matrix in old['matrices']:
 rows=[]
 for previous in matrix['rows']:
  key=previous['compiler'],previous['workload'];build=next(r for r in profiles if(r['compiler'],r['workload'])==key);assert build['compiler_sha256']==compiler[1]and build['source_sha256']==digest(build['source']);a,b=build['reference_artifact'],build['artifact'];contract=verify(a,b);bind(build['source'],probes[key]['artifact'],b);foot=previous['footprints'][1];hw=previous['hardware_peak'][1];cy=previous['cycles'][1];size=previous['prg_bytes'][1];ram=previous['working_ram'][1];cases+=previous['cases']
  if key in metrics:
   assert key in {('zeropage-xor-addition-static','leaf')};current=metrics[key];assert current['cases']==previous['cases']==225 and current['prg_sha256']==digest(b);size2=current['footprint']['prg_bytes'];cy2=current['metrics']['cycles'];ram2=current['footprint']['linker']['resident_working_bytes'];foot2=current['footprint'];assert size-size2==4 and ram==ram2;assert current['metrics']['peak_hardware_stack_additional_bytes']==hw and contract['typed_word_groups']==1
   from call_calibration_protocol import cases as word_cases
   from parameter_alias_protocol import cases as xor_cases
   assert cy-cy2==8*sum(c.count for c in (xor_cases if key[1]=='xor'else word_cases)(key[1]))
   # All resource/policy fields are equal except the shortened loaded image and
   # how many instruction bytes were actually fetched inside it.
   ignored={'load_end_exclusive','prg_bytes','loaded_ram_bytes','timed_loaded_bytes_touched'}
   assert {k:v for k,v in foot.items()if k not in ignored}=={k:v for k,v in foot2.items()if k not in ignored},key
  else:
   assert contract['exact'];size2,cy2,ram2,foot2=size,cy,ram,foot
  rows.append(dict(compiler=key[0],workload=key[1],cases=previous['cases'],prg_bytes=[size,size2],cycles=[cy,cy2],working_ram=[ram,ram2],hardware_peak=[hw,hw],footprints=[foot,foot2],contract=contract,timing_evidence='All5656 before cases transfer through exact R209 images;225 changed production after calls fresh,5431 unchanged calls transfer through23 exact images. Each changed loop iteration saves8cycles, count0 saves0.'))
 matrices.append(dict(profile=matrix['profile'],rows=rows))
assert cases==5656 and len(bindings)==369
proofpaths=['proof/inventory-proof.json','proof/source-proof.json','proof/negative-proof.json','primitive/proof.json','impact/proof.json','vice/proof.json'];proofs={}
for name in proofpaths:
 path=w/name;r=json.loads(path.read_text());assert r['status']=='green'
 for file,sha in r['sha256'].items():assert digest(file)==sha,file;files.append(Path(file))
 files.append(path);proofs[name]=r
sp=proofs['proof/source-proof.json'];assert sp['fresh_source_pairs']==69632 and len(sp['rows'])==1;assert proofs['proof/negative-proof.json']['static_negative_cases']==20 and proofs['proof/negative-proof.json']['runtime_negative_cases']==5;assert proofs['primitive/proof.json']['fresh_backend_pairs']==17825792 and proofs['primitive/proof.json']['negative_cases']==16;assert proofs['impact/proof.json']['paired_traces']==11 and proofs['impact/proof.json']['all_protocol_cases_checked']==225;assert proofs['vice/proof.json']['source_cases']==10 and proofs['vice/proof.json']['steps']==4
assert '1428/1428 tests passed'in(w/'gates.log').read_text()and'Ran 14 tests'in(w/'gates.log').read_text()and'Ran 4 tests'in(w/'gates.log').read_text();assert'TestUnexpectedResult'in(w/'unit-red.log').read_text()and'All 2 tests passed'in(w/'unit-green.log').read_text();assert'74 fixtures'in(w/'sections-run.log').read_text()and not(w/'format.log').read_text();assert(w/'production/host.log').read_text().splitlines()[-1]=='host-emulated 230 language pass, 571 language compile-fail, 9 language runtime-fail, 109 smoke cases'
control=json.loads((out/'round38-corpus-invariants.json').read_text())['saved_control_sources'];assert len(control)==103 and all(before[s]['prg_sha256']==after[s]['prg_sha256']for s in control);base=Path('build/opt-after/round137/after-cwd/build/emu');sidecars=[]
for p in sorted(base.rglob('*')):
 if p.is_file()and('.zpmod'in p.name or p.suffix.lower()=='.d64'):
  current=Path('build/emu')/p.relative_to(base);assert p.read_bytes()==current.read_bytes();sidecars.append(str(p.relative_to(base)));files.extend([p,current])
assert len(sidecars)==818
sources=[]
for row in old['source_archive']:
 assert digest(row['source'])==row['sha256']and input_digest(row['source'])==row['input_sha256'];archive=out/('round210-source-'+row['name']+'.zp64');outputs[archive.name]=Path(row['source']).read_text();sources.append(dict(row,archived_source=str(archive)));files.append(Path(row['source']))
assert len(sources)==98
patch=''
for name,round_ in[('pipeline.zig',209),('inline_word_transfers.zig',208)]:
 current=Path('src/codegen/tass64')/name;baseline=w/(name[:-4]+'-before.zig');assert baseline.read_bytes()==(out/('round'+str(round_)+'-code-'+name)).read_bytes();outputs['round210-code-'+name]=current.read_text();patch+=''.join(difflib.unified_diff(baseline.read_text().splitlines(keepends=True),current.read_text().splitlines(keepends=True),fromfile='a/'+str(current),tofile='b/'+str(current)));files.extend([baseline,current])
assert Path('src/codegen/tass64/inline_word_transfers.zig').read_bytes()==(w/'word-prototype.zig').read_bytes()
for round_,name in[(209,'readonly_argument_loads.zig'),(209,'cfg_dead_values.zig'),(207,'private_local_stores.zig'),(204,'readonly_parameter_alias.zig'),(205,'commutative_operands.zig'),(205,'register_values.zig')]:
 source=Path('src/codegen/tass64')/name;archive=out/('round'+str(round_)+'-code-'+name);assert source.read_bytes()==archive.read_bytes();files.extend([source,archive])
for directory,prefix in[(w,''),(w/'proof','proof-'),(w/'primitive','primitive-')]:
 for pattern in('*.py','*.cpp','*.zig'):
  for p in sorted(directory.glob(pattern)):outputs['round210-'+prefix+p.name]=p.read_text();files.append(p)
for directory in('build/opt-after/round198/native','build/opt-after/round200/bisim','build/opt-after/round201/proof'):files.extend(Path(directory).glob('*.py'))
files.extend(p for p in Path('third_party/peddle').rglob('*')if p.is_file()and p.suffix in('.cpp','.h','.hpp'));files.extend([Path('../sidetris-compiler-comparison/tools/oscar64/oscar64/NativeCodeGenerator.cpp'),Path('../sidetris-compiler-comparison/tools/prog8c-12.3.5-all.jar'),Path('build/opt-after/round208/oscar-transfer-reference.txt'),Path('build/opt-after/round205/prog8-shuffle-reference.txt')])
for rel in('gates.log','cli.log','format.log','sections-run.log','sections.log','section-check.sh','unit.log','unit-red.log','unit-green.log','prototype-build.log','profile-probe.log','probe/profile-builds.json','probe/profile-measurements.json','production/host.log','production/profile-builds.json','production/profile-measurements.json','production/corpus-before.json','production/corpus-after.json','production/corpus-changes.json','production/measure.log','impact.log','vice.log','proof/run.log','proof/inventory-driver.log','proof/negative-driver.log','primitive/run.log','next-carry-census.json','next-cross-x-census.json'):files.append(w/rel)
_,original=load_snapshot(out/'round137-before.jsonl');assert len(original)==321 and original.keys()<=after.keys()and all(a['input_sha256']==after[s]['input_sha256']for s,a in original.items());overall=dict(common_exact_input_artifacts=321,size_delta=sum(after[s]['prg_bytes']-r['prg_bytes']for s,r in original.items()),cycles_delta=sum(after[s].get('cycles',0)-r.get('cycles',0)for s,r in original.items()));assert overall==old['combined_rounds137_209']
report=dict(status='green',compiler_before_sha256=compiler[0],compiler_after_sha256=compiler[1],paired_corpus=345,changed=changes,corpus_byte_delta=0,corpus_cycle_delta=0,corpus_data_bytes_reclaimed=0,matrices=matrices,profiles_total=24,profiles_changed=1,profiles_unchanged=23,fresh_profile_calls_after=225,reused_profile_calls_before=5656,reused_unchanged_profile_calls_after=5431,total_profile_protocol_cases_per_compiler=5656,fresh_source_pairs=69632,fresh_backend_pairs=17825792,independent_opcode_page_replays=11,vice_source_cases=10,vice_steps=4,prototype_production_bindings=bindings,module_placement_prgs_equal=103,module_sidecars_equal=818,source_archive=sources,combined_rounds137_210=overall,proofs=proofs,corpus_contracts=contracts,method='Existing private inline word coalescing gains an exact optional callee TAY/TXA shape. Four transfers disappear; complete actual input low/high publications use Y/A, with original u16 AST/slot/width/private root and pure closure unchanged. Existing RAM-backed argument fields remain byte-identical and independently full-type/ordinary-address/alias checked in both phases. Exact raw group entry/exit/every outside retained instruction and all real/root/other logical boundaries; one private pure inline entry preserves complete source values rather than a public physical register ABI. No masks, CPU supplied from shadows, memory operation reordering or allocation/ZP/stack changes. Static addition222→218B/975165→889405cy/16 workingB equal;225 fresh changed after calls save8cycles per iteration,23 exact profiles transfer5431 cases,all5656 before timings through exact R209. All345 corpus images exact and full production host fresh; cached separately exact R209 prototype corpus binds to current production, not claimed as fresh R210 prototype corpus executions.69632 fresh source pairs,17825792 fresh backend pairs for both old/new shapes with ADC/SBC0/1/129/255,all high/low words times16 C/D/I/V incl invalid BCD plus full-status permutation; derived X/four rotating SPs, not Cartesian all-state theorem.20 static/five runtime/16 backend adverse controls include equal-valued input and retained RAM identities and actual extra PHA/PLA equal CPU.11 opcode/page traces/all225 deltas attribute8cycles per iteration to TAX/TYA/TAY/TXA,no page or HW opcode change.1428Zig/14report/fourprotocol/74sections/fullhost,10VICEcases/foursteps normal IRQ,369 exact emission bindings. Stack correctness control shares recurrence but differs in protected root layout, not an ABI-matched timing comparison.98 source/refactor archives, original/prior histories and pinned Oscar64/Prog8 context retained; Peddle PLA callback limit and source D-clear/four rotating SP scope remain. Next census identifies three carry-fusion packets and no remaining extra-TAY packet in the24 profiles.',sha256={str(p):digest(p)for p in files})
outputs.update({'round210-extra-low-save.json':json.dumps(report,indent=2)+'\n','round210-implementation.patch':patch,'round210-comparison.md':'# Round210 extra low-save coalescing\n\n'+compare(before,after)})
for phase,rows in(('before',before),('after',after)):
 meta=dict(format='zeropage-optimization-v1',round=210,phase=phase,compiler_sha256=compiler[phase=='after'],timing_model=TIMING_MODEL);outputs['round210-'+phase+'.jsonl']='\n'.join(json.dumps(r,sort_keys=True)for r in[meta,*[rows[s]for s in sorted(rows)]])+'\n'
if '--check'in sys.argv:
 for name,data in outputs.items():assert(out/name).read_text()==data,name
 print('R210 exact replay green',len(report['sha256']),'hashes',len(sources),'source archives',overall)
else:
 for name,data in outputs.items():(out/name).write_text(data)
 print('R210 frozen',len(report['sha256']),'hashes',len(sources),'source archives',overall)
