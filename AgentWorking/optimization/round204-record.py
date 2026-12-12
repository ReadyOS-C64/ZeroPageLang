"""Freeze late unread parameter storage and retain exact original/prior histories."""
import difflib,json,re,sys
from pathlib import Path
if not __debug__:raise SystemExit('assertions required')
sys.path.insert(0,'scripts');from optimization_report import digest,input_digest,load_snapshot,compare,TIMING_MODEL
sys.path.insert(0,'build/opt-after/round204');from contracts import verify
w=Path('build/opt-after/round204');out=Path('AgentWorking/optimization');outputs={};files=[Path(__file__)];compiler=[digest(w/('zp64c-'+p))for p in('before','after')];assert compiler==['cfa7b445b3faede80b5d96f1c9aa8b424c0dd89e30a8fc10eb45ee6eabf5ad96','72789fdaa704953dbe90ab0c6f117179768e9e790370a42760129b1f4501b2e7'];files.extend(w/('zp64c-'+p)for p in('before','after','prototype'))
_,prior=load_snapshot(out/'round203-after.jsonl');before=json.loads((w/'corpus-before.json').read_text());after=json.loads((w/'corpus-after.json').read_text());changes=json.loads((w/'corpus-changes.json').read_text());contracts=json.loads((w/'corpus-contracts.json').read_text());assert before==prior and len(before)==len(after)==345 and len(changes)==3;assert{key:sum(c[key]for c in changes.values())for key in('bytes','cycles')}==dict(bytes=-24,cycles=-24)
for source,a in before.items():
 b=after[source];assert a['source_sha256']==b['source_sha256']==digest(source)and a['input_sha256']==b['input_sha256']==input_digest(source);assert a.get('intercepted_calls')==b.get('intercepted_calls');assert verify(a['artifact'],b['artifact'])==contracts[source];assert dict(bytes=b['prg_bytes']-a['prg_bytes'],cycles=b.get('cycles',0)-a.get('cycles',0))==changes.get(source,dict(bytes=0,cycles=0))
 for r in(a,b):assert digest(r['artifact'])==r['prg_sha256'];files.extend(Path(r['artifact']+ext)for ext in('','.asm','.labels','.zpmap.json'))
 for k in('software_stack_written','software_stack_capacity'):assert a.get(k)==b.get(k)
proofpaths={'source':'proof/source-proof.json','ast':'proof/ast-evidence.json','static_negatives':'proof/static-negatives.json','runtime_negatives':'proof/negative-proof.json','corpus_static':'corpus-proof.json','target_bindings':'final-emission.json','backend':'primitive/proof.json','impact':'impact/proof.json','vice':'vice/proof.json'};proofs={k:json.loads((w/p).read_text())for k,p in proofpaths.items()};seen=set()
def checkproof(p):
 assert p['status']=='green'
 for file,sha in p['sha256'].items():
  path=Path(file);assert digest(path)==sha,file;files.append(path)
  if path.suffix=='.json'and path.resolve()not in seen:
   seen.add(path.resolve());child=json.loads(path.read_text(encoding='utf-8-sig'))
   if isinstance(child,dict)and'sha256'in child and child.get('status')=='green':checkproof(child)
for name,p in proofs.items():checkproof(p);files.append(w/proofpaths[name])
assert proofs['source']['fresh_source_pairs']==69632 and len(proofs['source']['rows'])==1
assert proofs['source']['rows'][0]['compiler_after_sha256']==digest(w/'zp64c-prototype')
assert proofs['static_negatives']['negative_cases']==19 and proofs['runtime_negatives']['negative_cases']==6 and len(proofs['corpus_static']['rows'])==3
assert proofs['target_bindings']['artifacts']==369 and proofs['target_bindings']['compiler_production_sha256']==compiler[1]
assert proofs['backend']['paired_cases']==131072 and proofs['backend']['negative_cases']==2
assert proofs['impact']['paired_cases']==12 and proofs['vice']['source_cases']==10 and proofs['vice']['steps']==4
assert'1404/1404 tests passed'in(w/'unit-final.log').read_text()and'Ran 14 tests'in(w/'unit-final.log').read_text()and'Ran 4 tests'in(w/'unit-final.log').read_text();assert'All 208 tests passed.'in(w/'targeted-final.log').read_text();assert(w/'host-final.log').read_text().splitlines()[-1]=='host-emulated 230 language pass, 571 language compile-fail, 9 language runtime-fail, 109 smoke cases';assert'74 fixtures'in(w/'sections-run.log').read_text()and not(w/'format.log').read_text()
oldrecord=out/'round203-byte-parameter-alias.json';r203=json.loads(oldrecord.read_text());files.append(oldrecord);matrices=[]
builds=json.loads((w/'profile-builds.json').read_text());measurement=json.loads((w/'profile-measurements.json').read_text());newmetrics={(r['compiler'],r['workload']):r for r in measurement['changed']};assert measurement['fresh_native_calls']==225 and measurement['unchanged_exact_profiles']==23;assert len(builds)==24
changed_profiles=total_cases=0
from call_calibration_protocol import cases
for group in r203['matrices']:
 rows=[]
 for old in group['rows']:
  key=(old['compiler'],old['workload']);build=next(b for b in builds if(b['compiler'],b['workload'])==key);assert build['source_sha256']==digest(build['source'])and build['compiler_sha256']==compiler[1];a,b=build['reference_artifact'],build['artifact'];contract=verify(a,b);changed=key in newmetrics;changed_profiles+=changed;total_cases+=old['cases']
  for im in(a,b):files.extend(Path(im+ext)for ext in('','.asm','.labels','.zpmap.json'))
  size=old['prg_bytes'][1];cycles_=old['cycles'][1];working=old['working_ram'][1];foot=old['footprints'][1];hw=old['hardware_peak'][1]
  if changed:
   new=newmetrics[key];assert key==('zeropage-xor-addition-static','leaf')and new['cases']==225;assert size-new['footprint']['prg_bytes']==8 and cycles_-new['metrics']['cycles']==85760 and working-new['footprint']['linker']['resident_working_bytes']==2
   for field in('software_stack','software_stack_written_high_water','timed_zp_bytes','total_distinct_zp_bytes'):assert foot[field]==new['footprint'][field]
   assert hw==new['metrics']['peak_hardware_stack_additional_bytes']
   previous=next(r for r in json.loads(Path('build/opt-after/round202/xor-after/xor-measurements.json').read_text())['rows']if r['compiler']==key[0]);assert previous['prg_sha256']==digest(a)and previous['metrics']['cycles']==cycles_;inputs={c.name:c for c in cases('leaf')}
   for x,y in zip(previous['cases_detail'],new['cases_detail'],strict=True):assert x['name']==y['name']and x['cycles']-y['cycles']==8*inputs[x['name']].count
   sizes=[size,new['footprint']['prg_bytes']];timings=[cycles_,new['metrics']['cycles']];ram=[working,new['footprint']['linker']['resident_working_bytes']];feet=[foot,new['footprint']]
  else:assert contract['exact'];sizes=[size]*2;timings=[cycles_]*2;ram=[working]*2;feet=[foot]*2
  rows.append(dict(compiler=key[0],workload=key[1],cases=old['cases'],prg_bytes=sizes,cycles=timings,working_ram=ram,hardware_peak=[hw]*2,footprints=feet,contract=contract,timing_evidence='saved exact R203 baseline; fresh225 after cases for changed profile,23 unchanged targets reuse prior timings'))
 matrices.append(dict(profile=group['profile'],rows=rows))
assert changed_profiles==1 and total_cases==5656
files.extend(w/p for p in('profile-builds.json','profile-measurements.json'))
control_sources=json.loads((out/'round38-corpus-invariants.json').read_text())['saved_control_sources'];assert len(control_sources)==103 and all(before[s]['prg_sha256']==after[s]['prg_sha256']for s in control_sources);sidecarbase=Path('build/opt-after/round137/after-cwd/build/emu');sidecars=[]
for p in sorted(sidecarbase.rglob('*')):
 if p.is_file()and('.zpmod'in p.name or p.suffix.lower()=='.d64'):assert p.read_bytes()==(Path('build/emu')/p.relative_to(sidecarbase)).read_bytes();sidecars.append(str(p.relative_to(sidecarbase)))
assert len(sidecars)==818
sources={}
for row in r203['source_archive']:assert digest(row['source'])==row['sha256']and input_digest(row['source'])==row['input_sha256'];sources[Path(row['source']).resolve()]=(Path(row['source']),row['name'])
source_rows=[]
for path,name in sources.values():
 target=out/('round204-source-'+name+'.zp64');outputs[target.name]=path.read_text();source_rows.append(dict(name=name,source=str(path),sha256=digest(path),input_sha256=input_digest(path),archived_source=str(target)));files.append(path)
assert len(source_rows)==98
code=[(w/(Path(name).stem+'-before.zig'),Path('src/codegen/tass64')/name)for name in('private_local_stores.zig','readonly_parameter_alias.zig','pipeline.zig')];patch=''
for old,current in code:
 patch+=''.join(difflib.unified_diff(old.read_text().splitlines(keepends=True)if old else[],current.read_text().splitlines(keepends=True),fromfile='a/'+str(current)if old else'/dev/null',tofile='b/'+str(current)));outputs['round204-code-'+current.name]=current.read_text();files.append(current)
 if old:files.append(old)
for directory,prefix in[(w,''),(w/'proof','proof-'),(w/'primitive','primitive-')]:
 for p in sorted(directory.glob('*.py'))+sorted(directory.glob('*.cpp'))+sorted(directory.glob('*.zig')):outputs['round204-'+prefix+p.name]=p.read_text();files.append(p)
for directory in('build/opt-after/round198/native','build/opt-after/round200/bisim','build/opt-after/round201/proof'):files.extend(Path(directory).glob('*.py'))
files.extend(p for p in Path('third_party/peddle').rglob('*')if p.is_file()and p.suffix in('.cpp','.h','.hpp'))
for rel in('unit-final.log','targeted-final.log','host-final.log','cli.log','format.log','sections.log','sections-run.log','section-check.sh','contracts.log','corpus-before.json','corpus-after.json','corpus-changes.json','corpus-contracts.json','impact.log','vice.log','final-emission.log','proof/driver.log','proof/static-negative-driver.log','proof/negative-driver.log','corpus-audit.log','measure.log','primitive/driver.log','primitive/generator.log','byte-no-gain-source.zp64','byte-before.prg','byte-prototype.prg'):files.append(w/rel)
prior_primitive=[]
for round_,name in[(197,'register_values.zig'),(198,'dead_cpu_results.zig')]:
 current=Path('src/codegen/tass64')/name;archive=out/('round'+str(round_)+'-code-'+name);assert digest(current)==digest(archive);p=Path('build/opt-after')/('round'+str(round_))/'primitive/proof.json';checkproof(json.loads(p.read_text()));files.extend([p,current,archive]);prior_primitive.append(dict(round=round_,record=str(p),fresh_R204_pairs=0))
_,start=load_snapshot(out/'round137-before.jsonl');assert len(start)==321 and start.keys()<=after.keys()and all(a['input_sha256']==after[s]['input_sha256']for s,a in start.items());overall=dict(common_exact_input_artifacts=321,size_delta=sum(after[s]['prg_bytes']-a['prg_bytes']for s,a in start.items()),cycles_delta=sum(after[s].get('cycles',0)-a.get('cycles',0)for s,a in start.items()));assert overall['size_delta']==-6062 and overall['cycles_delta']==-104286
report=dict(status='green',compiler_before_sha256=compiler[0],compiler_after_sha256=compiler[1],paired_corpus=345,changed=changes,corpus_byte_delta=-24,corpus_cycle_delta=-24,corpus_data_bytes_reclaimed=6,corpus_instruction_cycles_removed=24,corpus_branch_page_delta=0,corpus_indexed_page_delta=0,matrices=matrices,profiles_total=24,profiles_changed=1,profiles_unchanged=23,fresh_profile_calls_after=225,reused_profile_calls_before=5656,reused_unchanged_profile_calls_after=5431,total_profile_protocol_cases_per_compiler=5656,fresh_source_pairs=69632,fresh_backend_primitive_pairs=131072,prior_primitive_evidence=prior_primitive,independent_profile_and_corpus_replays=12,vice_source_cases=10,vice_steps=4,module_placement_prgs_equal=103,module_sidecars_equal=818,combined_rounds137_204=overall,source_archive=source_rows,proofs=proofs,method='New bounded late-parameter mode reuses existing unread storage/numeric-pointer proof. Existing general/real modes are retained via a mode enum. Shared balanced logical span and closed snapshot helpers distinguish logical caller from physical scope; no actual formal read, other writer, outside entry/address use, HW/mode effect or alias-root reclamation is admitted. Exact raw-source parameter kind/declared width, scalar pure closure, one adjacent STA or STA/STX packet and actual complete publications precede exact allocation removal. No alias to a literal or type narrowing. No source/API/ABI/flag/ZP/stack policy change. One static addition profile saves8B/85760 cycles/2 working bytes;23 profiles exact. Three corpus snapshots save24B/24cy/6 data bytes;342 images exact. Before timings transfer from exact frozen R203;225 changed after-profile cases are freshly timed,23 others transfer exact targets. Prototype actual source proof69632 pairs binds final production through369 exact outputs and independent final host/profile/VICE gates. Complete actual byte/word publications/logical snapshots, typed reads, raw physical/root CPU/SP, hardware activity and mapped RAM remain without masks. Source-boundary counts are bytes. Source grids D-clear/four rotating SPs. A separate production-generated backend grid131072 pairs supplies all256 A/status bytes per byte/word family and covers every AX word payload through an invertible status-dependent X permutation, with derived Y/four rotating SPs; it is not an all-register/status/SP Cartesian proof or source-language oracle. Carry/decimal behavior, all raw output CPU/SP and actual old RAM writes/new register publications agree; two equal-CPU controls detect corruption.19 static and6 source-runtime negatives remain distinct. VICE uses the changed static addition source and existing stack leaf with the same integer recurrence but different protected root layout; it is a control gate rather than ABI-matched timing comparison. Pinned Peddle PLA callback omission remains.98 prior source archives and original/prior histories retained.',sha256={str(p):digest(p)for p in files})
outputs.update({'round204-late-unread-parameters.json':json.dumps(report,indent=2)+'\n','round204-implementation.patch':patch,'round204-comparison.md':'# Round204 late unread parameter storage\n\n'+compare(before,after)})
for phase,rows in(('before',before),('after',after)):
 meta=dict(format='zeropage-optimization-v1',round=204,phase=phase,compiler_sha256=compiler[phase=='after'],timing_model=TIMING_MODEL);outputs['round204-'+phase+'.jsonl']='\n'.join(json.dumps(r,sort_keys=True)for r in[meta,*[rows[s]for s in sorted(rows)]])+'\n'
if '--check'in sys.argv:
 for name,data in outputs.items():assert(out/name).read_text()==data,name
 print('R204 exact record replay green',len(report['sha256']),'hashes',len(source_rows),'source archives',overall)
else:
 for name,data in outputs.items():(out/name).write_text(data)
 print('R204 frozen',len(report['sha256']),'hashes',len(source_rows),'source archives',overall)
