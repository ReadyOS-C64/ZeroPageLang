"""Freeze the full R211 bundle, original sources, component impacts and controls."""
import difflib,json,sys
from pathlib import Path
sys.path.insert(0,'scripts');from optimization_report import digest,input_digest,load_snapshot,compare,TIMING_MODEL
w=Path('build/opt-after/round211');out=Path('AgentWorking/optimization');oldpath=out/'round210-extra-low-save.json';old=json.loads(oldpath.read_text());files=[Path(__file__),oldpath];outputs={};compilers=[digest(w/('zp64c-'+ph))for ph in('before','after')];assert compilers[0]==old['compiler_after_sha256']=='8c5819fb37b3003618a3e596d22188fcd5affe3012bda01a8f1732bd8bfd8121';assert compilers[1]=='45a186ea76fb80bf4460ae4cd311963ab03a50d0f1dd0c55479b714687ea4f8e';files.extend(w/('zp64c-'+s)for s in('before','after','a','b','c','d'))
_,prior=load_snapshot(out/'round210-after.jsonl');before=json.loads((w/'production/corpus-before.json').read_text());after=json.loads((w/'production/corpus-after.json').read_text());changes=json.loads((w/'production/corpus-changes.json').read_text());assert before==prior and len(after)==345 and list(changes)==['tests/fixtures/emu/lang/pass/optimization_reference/oscar64_odd_constant_multiply.zp64'];assert next(iter(changes.values()))==dict(bytes=-2,cycles=-16)
proto=json.loads((w/'host-d/corpus-after.json').read_text());bindings=[]
def bind(source,a,b):
 for ext in('','.asm','.labels'):
  p,q=Path(a+ext),Path(b+ext);assert p.read_bytes()==q.read_bytes(),(source,ext);files.extend((p,q))
 maps=[]
 for path in(a,b):
  p=Path(path+'.zpmap.json');m=json.loads(p.read_text());m['prg'].pop('path');maps.append(m);files.append(p)
 assert maps[0]==maps[1];bindings.append(dict(source=source,prototype=a,production=b,prg_sha256=digest(b),kind='fresh R211 same-source emission'))
for source,b in after.items():
 a=before[source];assert a['source_sha256']==b['source_sha256']==digest(source)and a['input_sha256']==b['input_sha256']==input_digest(source);assert a.get('software_stack_written')==b.get('software_stack_written')and a.get('software_stack_capacity')==b.get('software_stack_capacity');bind(source,proto[source]['artifact'],b['artifact'])
 for row in(a,b):
  assert digest(row['artifact'])==row['prg_sha256'];files.extend(Path(row['artifact']+ext)for ext in('','.asm','.labels','.zpmap.json'))
 if source not in changes:assert a['prg_sha256']==b['prg_sha256']and a.get('cycles')==b.get('cycles')and a.get('instructions')==b.get('instructions')and a.get('intercepted_calls')==b.get('intercepted_calls')
 # Every corpus line is preserved except one independently traced permutation.
 aa,bb=[Path(row['artifact']+'.asm').read_text().splitlines()for row in(a,b)];assert len(aa)==len(bb)
 if source in changes:
  delta=[(i,x.strip(),y.strip())for i,(x,y)in enumerate(zip(aa,bb))if x!=y];assert [(x,y)for i,x,y in delta]==[('lda zeropage_math_tmp+1','txa'),('adc times9_value+1','adc zeropage_math_tmp+1')]
 else:assert aa==bb
builds=json.loads((w/'production/profile-builds.json').read_text());metricpath=w/'production/profile-measurements.json';measured=json.loads(metricpath.read_text());metrics={(r['compiler'],r['workload']):r for r in measured['changed']};probes={(r['compiler'],r['workload']):r for r in json.loads((w/'stage-d/profile-builds.json').read_text())};assert len(builds)==24 and len(metrics)==5 and measured['fresh_native_calls']==1125 and measured['unchanged_exact_profiles']==19
expected={('zeropage-static','leaf'):(4,64320,0),('zeropage-default-static','leaf'):(13,150080,2),('zeropage-default-static','nested'):(32,385344,4),('zeropage-xor-addition-static','leaf'):(12,150080,2),('zeropage-masked-static','leaf'):(8,85760,2)};matrices=[];cases=0
certs={}
for r in json.loads((w/'proof/source-proof.json').read_text())['rows']:certs[r['profile'],r['workload']]=r['certificate']
for matrix in old['matrices']:
 rows=[]
 for prev in matrix['rows']:
  key=prev['compiler'],prev['workload'];b=next(r for r in builds if(r['compiler'],r['workload'])==key);assert b['compiler_sha256']==compilers[1]and b['source_sha256']==digest(b['source']);a,z=b['reference_artifact'],b['artifact'];bind(b['source'],probes[key]['artifact'],z);size=prev['prg_bytes'][1];cy=prev['cycles'][1];ram=prev['working_ram'][1];foot=prev['footprints'][1];hw=prev['hardware_peak'][1];cases+=prev['cases'];assert Path(a).stat().st_size==size
  if key in metrics:
   m=metrics[key];assert m['prg_sha256']==digest(z)and m['cases']==prev['cases']==225;size2=m['footprint']['prg_bytes'];cy2=m['metrics']['cycles'];ram2=m['footprint']['linker']['resident_working_bytes'];foot2=m['footprint'];assert(size-size2,cy-cy2,ram-ram2)==expected[key];assert m['metrics']['peak_hardware_stack_additional_bytes']==hw
   ignore={'load_end_exclusive','prg_bytes','loaded_ram_bytes','timed_loaded_bytes_touched','timed_loaded_bytes_written','linker'};assert {k:v for k,v in foot.items()if k not in ignore}=={k:v for k,v in foot2.items()if k not in ignore};assert {k:v for k,v in foot['linker'].items()if k!='resident_working_bytes'}=={k:v for k,v in foot2['linker'].items()if k!='resident_working_bytes'}
   contract=dict(exact=False,source_certificate=certs[key],complete_actual_source_values=True,original_types_mutability_and_interfaces=True)
  else:
   for ext in('','.asm','.labels'):assert Path(a+ext).read_bytes()==Path(z+ext).read_bytes()
   size2,cy2,ram2,foot2=size,cy,ram,foot;contract=dict(exact=True)
  rows.append(dict(compiler=key[0],workload=key[1],cases=prev['cases'],prg_bytes=[size,size2],cycles=[cy,cy2],working_ram=[ram,ram2],hardware_peak=[hw,hw],footprints=[foot,foot2],contract=contract,timing_evidence='1125 changed production after calls fresh;4531 unchanged after and all5656 before calls transferred only through exact saved images. All24 source-policy and static/stack profiles retained.'))
 matrices.append(dict(profile=matrix['profile'],rows=rows))
assert cases==5656 and len(bindings)==369
proofs={}
for rel in('proof/inventory-proof.json','proof/source-proof.json','proof/negative-proof.json','primitive/proof.json','impact/proof.json','vice/proof.json'):
 p=w/rel;d=json.loads(p.read_text());assert d['status']=='green'
 for file,h in d['sha256'].items():assert digest(file)==h,file;files.append(Path(file))
 files.append(p);proofs[rel]=d
assert proofs['proof/source-proof.json']['fresh_source_pairs']==348160 and proofs['primitive/proof.json']['fresh_backend_pairs']==32309248
assert(proofs['proof/negative-proof.json']['static_negative_cases'],proofs['proof/negative-proof.json']['runtime_negative_cases'])==(26,11)
assert(proofs['impact/proof.json']['paired_traces'],proofs['impact/proof.json']['all_protocol_cases_checked'])==(56,1125);assert(proofs['vice/proof.json']['source_cases'],proofs['vice/proof.json']['steps'])==(35,14)
assert'1439/1439 tests passed'in(w/'gates.log').read_text()and'Ran 14 tests'in(w/'gates.log').read_text()and'Ran 4 tests'in(w/'gates.log').read_text();assert'TestUnexpectedResult'in(w/'unit-red.log').read_text()and'All 2 tests passed'in(w/'unit-green.log').read_text();assert'74 fixtures'in(w/'sections-run.log').read_text();assert(w/'production/host.log').read_text().splitlines()[-1]=='host-emulated 230 language pass, 571 language compile-fail, 9 language runtime-fail, 109 smoke cases'
control=json.loads((out/'round38-corpus-invariants.json').read_text())['saved_control_sources'];assert len(control)==103 and all(before[s]['prg_sha256']==after[s]['prg_sha256']for s in control);base=Path('build/opt-after/round137/after-cwd/build/emu');sidecars=[]
for p in sorted(base.rglob('*')):
 if p.is_file()and('.zpmod'in p.name or p.suffix.lower()=='.d64'):
  current=Path('build/emu')/p.relative_to(base);assert p.read_bytes()==current.read_bytes();sidecars.append(str(p.relative_to(base)));files.extend((p,current))
assert len(sidecars)==818
sources=[]
for row in old['source_archive']:
 assert digest(row['source'])==row['sha256']and input_digest(row['source'])==row['input_sha256'];archive=out/('round211-source-'+row['name']+'.zp64');outputs[archive.name]=Path(row['source']).read_text();sources.append(dict(row,archived_source=str(archive)));files.append(Path(row['source']))
assert len(sources)==98
patch=''
for name in('pipeline.zig','commutative_operands.zig','private_local_stores.zig','cfg_dead_values.zig','widening_carry.zig'):
 current=Path('src/codegen/tass64')/name;baseline=w/(name[:-4]+'-before.zig');previous=baseline.read_text()if baseline.exists()else'';outputs['round211-code-'+name]=current.read_text();patch+=''.join(difflib.unified_diff(previous.splitlines(keepends=True),current.read_text().splitlines(keepends=True),fromfile='a/'+str(current),tofile='b/'+str(current)));files.append(current)
 if baseline.exists():files.append(baseline)
 if name!='pipeline.zig':assert current.read_bytes()==(w/('candidate-'+name)).read_bytes();files.append(w/('candidate-'+name))
components=[]
for stage in('a','b','c','d'):
 p=w/('stage-'+stage)/'profile-builds.json';m=w/('stage-'+stage)/'profile-measurements.json';b=json.loads(p.read_text());v=json.loads(m.read_text());assert len(b)==24 and all(digest(r['source'])==r['source_sha256']for r in b);components.append(dict(stage=stage,compiler_sha256=digest(w/('zp64c-'+stage)),changed_profiles=len(v['changed']),metrics=[dict(compiler=r['compiler'],workload=r['workload'],prg_bytes=r['footprint']['prg_bytes'],cycles=r['metrics']['cycles'],working_ram=r['footprint']['linker']['resident_working_bytes'])for r in v['changed']]));files.extend((p,m))
 for r in b:files.extend(Path(r['artifact']+ext)for ext in('','.asm','.labels','.zpmap.json'))
for directory,prefix in[(w,''),(w/'proof','proof-'),(w/'primitive','primitive-')]:
 for pattern in('*.py','*.cpp','*.zig'):
  for p in sorted(directory.glob(pattern)):outputs['round211-'+prefix+p.name]=p.read_text();files.append(p)
files.extend(p for p in(w/'b0').iterdir()if p.is_file())
for rel in('gates.log','cli.log','format.log','sections-run.log','sections.log','section-check.sh','regressions.log','unit-red.log','unit-green.log','unit-a.log','unit-b.log','unit-c.log','unit-d.log','prototypes.log','prototype-c.log','prototype-d.log','stages-ab.log','stage-c.log','stage-d.log','production/host.log','host-d/host.log','host-d/corpus-after.json','production/profile-builds.json','production/profile-measurements.json','production/corpus-before.json','production/corpus-after.json','production/corpus-changes.json','production/measure.log','production/corpus.log','impact.log','vice.log','proof/run.log','proof/inventory-driver.log','proof/negative-driver.log','primitive/run.log'):files.append(w/rel)
files.extend(p for p in Path('third_party/peddle').rglob('*')if p.is_file()and p.suffix in('.cpp','.h','.hpp'))
_,original=load_snapshot(out/'round137-before.jsonl');assert len(original)==321 and original.keys()<=after.keys()and all(a['input_sha256']==after[s]['input_sha256']for s,a in original.items());overall=dict(common_exact_input_artifacts=321,size_delta=sum(after[s]['prg_bytes']-a['prg_bytes']for s,a in original.items()),cycles_delta=sum(after[s].get('cycles',0)-a.get('cycles',0)for s,a in original.items()));assert overall==dict(common_exact_input_artifacts=321,size_delta=-6127,cycles_delta=-105128)
files.append(w/'next-opportunity-census.json');outputs['round211-next-opportunity-census.json']=(w/'next-opportunity-census.json').read_text()
report=dict(status='green',compiler_before_sha256=compilers[0],compiler_after_sha256=compilers[1],paired_corpus=345,changed=changes,corpus_byte_delta=-2,corpus_cycle_delta=-16,corpus_data_bytes_reclaimed=0,matrices=matrices,profiles_total=24,profiles_changed=5,profiles_unchanged=19,profile_prg_bytes_delta_sum=-69,profile_cycles_delta_sum=-835584,profile_working_ram_delta_sum=-10,fresh_profile_calls_after=1125,reused_profile_calls_before=5656,reused_unchanged_profile_calls_after=4531,total_profile_protocol_cases_per_compiler=5656,component_stages=components,fresh_source_pairs=348160,fresh_backend_pairs=32309248,independent_opcode_page_replays=56,vice_source_cases=35,vice_steps=14,prototype_production_bindings=bindings,module_placement_prgs_equal=103,module_sidecars_equal=818,source_archive=sources,combined_rounds137_211=overall,proofs=proofs,method='Bundle A: ordinary complete-word high-byte operand already in actual X selects TXA/commuted ADC/AND/ORA/EOR with existing available-byte and source-consumer proofs. B: complete unread explicitly typed scalar-local assignments retain original mutability/full values; unique canonical allocations may be reclaimed after all references/aliases/metadata and numerical bounds close. Mutable locals admit multiple adjacent actual STA/STX publications; retained real bodies have unique sealed private entry/call/interior-label/terminal proofs. C: zero-high widening plus pure private high-constant add uses actual carry as complete original u16 high byte, with restricted source liveness; no source narrowing. It runs after readonly RAM argument cleanup. Five profiles save4/13/32/12/8B and6/14/36/14/8cy per iteration;RAM unchanged/-2/-4/-2/-2B. All24 static/stack/source-policy profiles and memory/ZP/software/HW budgets retained;19 exact timings transfer. Complete-source raw group endpoints/every outside instruction, actual source values and ordered retained events agree for348160 fresh pairs. Backend32309248 pairs include invalid BCD/16 C/D/I/V plus full-status permutations, derived remaining registers/four SPs, not all-state Cartesian proof.26 static/11 runtime adverse controls include equal-valued identity and actual extra PHA/PLA with equal raw CPU.56 actual traces/1125 per-case deltas explain all profile gains; one changed golden corpus program saves14 instruction plus2 indexed-page cycles.1439Zig/14report/fourprotocol/74sections/full fresh prototype and production host;35VICEcases/14steps normal IRQ.369 fresh exact prototype/production emissions,103modulePRGs/818sidecars exact,98 source/refactor archives. Original321 sinceR137:6127B/105128cy saved. No competitor refresh or source flags; source D-clear/backend status domains and Peddle PLA callback limit retained.',sha256={str(p):digest(p)for p in files})
outputs.update({'round211-carry-scalar-selection.json':json.dumps(report,indent=2)+'\n','round211-implementation.patch':patch,'round211-comparison.md':'# Round211 carry/scalar selection\n\n'+compare(before,after)})
for phase,rows in(('before',before),('after',after)):
 meta=dict(format='zeropage-optimization-v1',round=211,phase=phase,compiler_sha256=compilers[phase=='after'],timing_model=TIMING_MODEL);outputs['round211-'+phase+'.jsonl']='\n'.join(json.dumps(r,sort_keys=True)for r in[meta,*[rows[s]for s in sorted(rows)]])+'\n'
if '--check'in sys.argv:
 for name,data in outputs.items():assert(out/name).read_text()==data,name
 print('R211 exact replay green',len(report['sha256']),'hashes',len(sources),'source archives',overall)
else:
 for name,data in outputs.items():(out/name).write_text(data)
 print('R211 frozen',len(report['sha256']),'hashes',len(sources),'source archives',overall)
