"""Freeze one bounded commutation pass, with exact original/prior size/performance history."""
import difflib,json,shutil,sys
from pathlib import Path
sys.path.insert(0,'scripts');from optimization_report import digest,input_digest,load_snapshot,compare,TIMING_MODEL
w=Path('build/opt-after/round205');out=Path('AgentWorking/optimization');oldpath=out/'round204-late-unread-parameters.json';old=json.loads(oldpath.read_text());files=[Path(__file__),oldpath];outputs={};before=json.loads((w/'production/corpus-before.json').read_text());after=json.loads((w/'production/corpus-after.json').read_text());changes=json.loads((w/'production/corpus-changes.json').read_text());_,saved=load_snapshot(out/'round204-after.jsonl');assert before==saved and len(after)==345 and len(changes)==7;assert {k:sum(r[k]for r in changes.values())for k in('bytes','cycles')}==dict(bytes=-63,cycles=-826)
compiler=[digest(w/('zp64c-'+phase))for phase in('before','after')];assert compiler[0]==old['compiler_after_sha256'];files.extend(w/('zp64c-'+phase)for phase in('before','after','prototype','commute-only'))
def same_data(a,b):
 paths=[Path(a),Path(b)];maps=[json.loads(Path(str(p)+'.zpmap.json').read_text())for p in paths];raw=[p.read_bytes()for p in paths];origin=[int.from_bytes(r[:2],'little')for r in raw];mapped=0
 for x,y in zip(maps[0]['sections'],maps[1]['sections'],strict=True):
  assert (x['owner'],x['kind'])==(y['owner'],y['kind'])
  if x['kind']=='code':continue
  assert (x['size'],x['labels'])==(y['size'],y['labels'])
  if x['size']:assert raw[0][x['start']-origin[0]+2:x['end']-origin[0]+2]==raw[1][y['start']-origin[1]+2:y['end']-origin[1]+2];mapped+=x['size']
 for field in('image','memory_regions','memory_placements','zero_page','software_stack'):assert maps[0].get(field)==maps[1].get(field)
 return mapped
bindings=[]
def bind(source,a,b):
 for ext in('','.asm','.labels'):
  x,y=Path(a+ext),Path(b+ext);assert x.read_bytes()==y.read_bytes(),(source,ext);files.extend([x,y])
 maps=[]
 for path in(a,b):p=Path(path+'.zpmap.json');m=json.loads(p.read_text());m['prg'].pop('path');maps.append(m);files.append(p)
 assert maps[0]==maps[1];bindings.append(dict(source=source,prototype=a,production=b,prg_sha256=digest(b)))
probe=json.loads((w/'probe/corpus-after.json').read_text())
for source,a in before.items():
 b=after[source];assert a['source_sha256']==b['source_sha256']==digest(source)and a['input_sha256']==b['input_sha256']==input_digest(source);assert a.get('intercepted_calls')==b.get('intercepted_calls');assert same_data(a['artifact'],b['artifact'])>=0
 assert {k:b.get(field,0)-a.get(field,0)for k,field in [('bytes','prg_bytes'),('cycles','cycles')]}==changes.get(source,dict(bytes=0,cycles=0));assert a.get('software_stack_written')==b.get('software_stack_written')and a.get('software_stack_capacity')==b.get('software_stack_capacity')
 for row in(a,b):assert digest(row['artifact'])==row['prg_sha256'];files.extend(Path(row['artifact']+ext)for ext in('','.asm','.labels','.zpmap.json'))
 bind(source,probe[source]['artifact'],b['artifact'])
profiles=json.loads((w/'production/profile-builds.json').read_text());measured=json.loads((w/'production/profile-measurements.json').read_text());metrics={(r['compiler'],r['workload']):r for r in measured['changed']};probes={(r['compiler'],r['workload']):r for r in json.loads((w/'commute-probe/profile-builds.json').read_text())};assert len(profiles)==24 and len(metrics)==6 and measured['fresh_native_calls']==1382 and measured['unchanged_exact_profiles']==18;matrices=[];cases=0
for m in old['matrices']:
 rows=[]
 for previous in m['rows']:
  key=previous['compiler'],previous['workload'];build=next(r for r in profiles if(r['compiler'],r['workload'])==key);assert build['compiler_sha256']==compiler[1]and build['source_sha256']==digest(build['source']);a,b=build['reference_artifact'],build['artifact'];assert Path(a).stat().st_size==previous['prg_bytes'][1];assert same_data(a,b)>=0;bind(build['source'],probes[key]['artifact'],b);foot=previous['footprints'][1];hw=previous['hardware_peak'][1];cy=previous['cycles'][1];size=previous['prg_bytes'][1];ram=previous['working_ram'][1];cases+=previous['cases']
  if key in metrics:
   current=metrics[key];assert current['cases']==previous['cases']and current['prg_sha256']==digest(b);after_size=current['footprint']['prg_bytes'];after_cycles=current['metrics']['cycles'];after_ram=current['footprint']['linker']['resident_working_bytes'];after_foot=current['footprint'];assert size-after_size in(3,6)and after_ram==ram;assert current['metrics']['peak_hardware_stack_additional_bytes']==hw
   for field in('software_stack','software_stack_written_high_water','timed_zp_bytes','total_distinct_zp_bytes'):assert foot[field]==after_foot[field]
  else:
   assert Path(a).read_bytes()==Path(b).read_bytes();after_size,after_cycles,after_ram,after_foot=size,cy,ram,foot
  rows.append(dict(compiler=key[0],workload=key[1],cases=previous['cases'],prg_bytes=[size,after_size],cycles=[cy,after_cycles],working_ram=[ram,after_ram],hardware_peak=[hw,hw],footprints=[foot,after_foot],timing_evidence='exact frozen R204 before; six changed profiles freshly timed (1382 calls);18 exact after targets transfer prior timings'))
 matrices.append(dict(profile=m['profile'],rows=rows))
assert cases==5656 and len(bindings)==369
proofpaths=['proof/source-proof.json','proof/negative-proof.json','primitive/proof.json','corpus-proof/proof.json','impact/proof.json','vice/proof.json'];proofs={};seen=set()
def validate(path):
 r=json.loads(path.read_text());assert r['status']=='green'
 for name,sha in r['sha256'].items():assert digest(name)==sha,name;files.append(Path(name))
 files.append(path);return r
for name in proofpaths:proofs[name]=validate(w/name)
assert proofs['proof/source-proof.json']['source_pairs']==417792 and len(proofs['proof/source-proof.json']['rows'])==6;assert proofs['primitive/proof.json']['paired_cases']==9961472;assert proofs['corpus-proof/proof.json']['context_pairs']==192;assert proofs['impact/proof.json']['paired_cases']==7;assert proofs['vice/proof.json']['source_cases']==20 and proofs['vice/proof.json']['steps']==8
assert '1409/1409 tests passed'in(w/'gates.log').read_text()and'Ran 14 tests'in(w/'gates.log').read_text()and'Ran 4 tests'in(w/'gates.log').read_text();assert'74 fixtures'in(w/'sections-run.log').read_text()and not(w/'format.log').read_text();assert(w/'production/host.log').read_text().splitlines()[-1]=='host-emulated 230 language pass, 571 language compile-fail, 9 language runtime-fail, 109 smoke cases'
control=json.loads((out/'round38-corpus-invariants.json').read_text())['saved_control_sources'];assert len(control)==103 and all(before[s]['prg_sha256']==after[s]['prg_sha256']for s in control);base=Path('build/opt-after/round137/after-cwd/build/emu');sidecars=[]
for p in sorted(base.rglob('*')):
 if p.is_file()and('.zpmod'in p.name or p.suffix.lower()=='.d64'):
  current=Path('build/emu')/p.relative_to(base);assert p.read_bytes()==current.read_bytes();sidecars.append(str(p.relative_to(base)));files.append(p)
assert len(sidecars)==818
sources=[]
for r in old['source_archive']:
 assert digest(r['source'])==r['sha256']and input_digest(r['source'])==r['input_sha256'];archive=out/('round205-source-'+r['name']+'.zp64');outputs[archive.name]=Path(r['source']).read_text();sources.append(dict(r,archived_source=str(archive)));files.append(Path(r['source']))
assert len(sources)==98
patch=''
for name in('register_values.zig','pipeline.zig','commutative_operands.zig'):
 current=Path('src/codegen/tass64')/name;prior=w/(name.removesuffix('.zig')+'-before.zig')if name!='commutative_operands.zig'else None;patch+=''.join(difflib.unified_diff(prior.read_text().splitlines(keepends=True)if prior else[],current.read_text().splitlines(keepends=True),fromfile='a/'+str(current)if prior else'/dev/null',tofile='b/'+str(current)));outputs['round205-code-'+name]=current.read_text();files.append(current)
 if prior:files.append(prior)
# Prior value-numbering algorithm is byte-identical except the narrow wrapper.
current=Path('src/codegen/tass64/register_values.zig').read_text();start=current.index('/// Narrow read-only interface');end=current.index('/// Value numbers describe bytes',start);assert current[:start]+current[end:]==(w/'register_values-before.zig').read_text()
for folder,prefix in[(w,''),(w/'proof','proof-'),(w/'primitive','primitive-'),(w/'corpus-proof','corpus-proof-')]:
 for pattern in('*.py','*.cpp','*.zig'):
  for p in sorted(folder.glob(pattern)):outputs['round205-'+prefix+p.name]=p.read_text();files.append(p)
for directory in('build/opt-after/round198/native','build/opt-after/round200/bisim','build/opt-after/round201/proof'):files.extend(Path(directory).glob('*.py'))
files.extend(p for p in Path('third_party/peddle').rglob('*')if p.is_file()and p.suffix in('.cpp','.h','.hpp'));files.extend([Path('../sidetris-compiler-comparison/tools/oscar64/oscar64/InterCode.cpp'),Path('../sidetris-compiler-comparison/tools/prog8c-12.3.5-all.jar'),w/'prog8-shuffle-reference.txt'])
for rel in('gates.log','cli.log','format.log','sections.py','section-check.sh','sections-run.log','sections.log','production/host.log','production/profile-builds.json','production/profile-measurements.json','production/corpus-before.json','production/corpus-after.json','production/corpus-changes.json','proof/run-verified.log','proof/negative-driver.log','corpus-proof.log','vice.log','primitive/run.log'):files.append(w/rel)
_,original=load_snapshot(out/'round137-before.jsonl');assert len(original)==321 and original.keys()<=after.keys()and all(a['input_sha256']==after[s]['input_sha256']for s,a in original.items());overall=dict(common_exact_input_artifacts=321,size_delta=sum(after[s]['prg_bytes']-r['prg_bytes']for s,r in original.items()),cycles_delta=sum(after[s].get('cycles',0)-r.get('cycles',0)for s,r in original.items()));assert overall==dict(common_exact_input_artifacts=321,size_delta=-6125,cycles_delta=-105112)
report=dict(status='green',compiler_before_sha256=compiler[0],compiler_after_sha256=compiler[1],paired_corpus=345,changed=changes,corpus_byte_delta=-63,corpus_cycle_delta=-826,corpus_data_bytes_reclaimed=0,corpus_instruction_cycles_removed=824,corpus_branch_page_delta=-2,corpus_indexed_page_delta=0,matrices=matrices,profiles_total=24,profiles_changed=6,profiles_unchanged=18,fresh_profile_calls_after=1382,reused_profile_calls_before=5656,reused_unchanged_profile_calls_after=4274,total_profile_protocol_cases_per_compiler=5656,source_pairs=417792,backend_pairs=9961472,corpus_context_pairs=192,independent_golden_opcode_page_replays=7,vice_source_cases=20,vice_steps=8,prototype_production_bindings=bindings,module_placement_prgs_equal=103,module_sidecars_equal=818,source_archive=sources,combined_rounds137_205=overall,proofs=proofs,method='Single bounded late operand selection after existing late parameter cleanup. ADC/AND/ORA/EOR plain RAM commutation retains actual incoming RHS A/AX and reads LHS, deleting LDA or LDX/LDA. Immediate RHS exact byte facts supported; no SBC/CMP/indexed/MMIO/ZP/public/module/placement or unknown effect speculation. Existing owned-byte numbering algorithms are text-identical except the narrow borrowed-model AvailableBytes wrapper; subsequent facts advance through actual rewritten operations. No source policy/API/type/ABI/flag/register/working RAM/ZP/software or hardware stack changes. All24 static/stack profiles retained. Baseline timings transfer from exact R204;1382 changed after cases freshly timed,18 exact targets transfer4274 prior after timings. Source proof417792 pairs binds complete actual operands and raw CPU at every retained instruction/group, strict unmodified read/write/HW journals and all mapped/external RAM; source domain D-clear/four rotating SPs. Backend9961472 pairs cover allbyteoperandpairs times16 CDIV combinations for carry-preserving byte/word forms and all256 supplied statuses for bounded CLC/SEC/literal families; derived word highs/fixed incoming Y/four rotating SPs, not fullwordpairs or allregister/SP/status Cartesian coverage and not a source integer oracle. Every original publication/logical-boundary text/value remains; only certified pure operation reads group. Separate192 fixed-fixture CPU contexts over3 of7 changed fixtures independently validate actual assertion-call arguments under the host interception contract; seven independent golden-host/opcode/page replays validate assertions and saved host metrics for all changed fixtures. Four broader relocation-sensitive fixtures have static certificates/host/golden replays, without a complete raw-instruction coupled replay. Six static/2 runtime adverse controls plus6 per-profile corrupt-input checks;20 VICEcases/8steps include actual stack counterparts. Combined cleanup prototype is explicitly unshipped: it saves another8B in one profile and is retained as next work; production is commute-only.98 source/refactor inputs unchanged; original/prior baselines immutable. Pinned Peddle hardware read-callback coverage limits remain.',sha256={str(p):digest(p)for p in files})
outputs.update({'round205-commutative-operands.json':json.dumps(report,indent=2)+'\n','round205-implementation.patch':patch,'round205-comparison.md':'# Round205 commutative operands\n\n'+compare(before,after)})
for phase,rows in(('before',before),('after',after)):
 meta=dict(format='zeropage-optimization-v1',round=205,phase=phase,compiler_sha256=compiler[phase=='after'],timing_model=TIMING_MODEL);outputs['round205-'+phase+'.jsonl']='\n'.join(json.dumps(r,sort_keys=True)for r in[meta,*[rows[s]for s in sorted(rows)]])+'\n'
if '--check'in sys.argv:
 for name,data in outputs.items():assert (out/name).read_text()==data,name
 print('R205 exact replay green',len(report['sha256']),'hashes',len(sources),'source archives',overall)
else:
 for name,data in outputs.items():(out/name).write_text(data)
 print('R205 frozen',len(report['sha256']),'hashes',len(sources),'source archives',overall)
