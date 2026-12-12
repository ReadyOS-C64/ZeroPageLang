"""Freeze typed byte parameter coalescing and retain exact original/prior histories."""
import difflib,json,re,sys
from pathlib import Path
if not __debug__:raise SystemExit('assertions required')
sys.path.insert(0,'scripts');from optimization_report import digest,input_digest,load_snapshot,compare,TIMING_MODEL
sys.path.insert(0,'build/opt-after/round203');from contracts import verify
w=Path('build/opt-after/round203');out=Path('AgentWorking/optimization');outputs={};files=[Path(__file__)];compiler=[digest(w/('zp64c-'+p))for p in('before','after')];assert compiler==['72a865a2fef2e8f7e41c42814f5589be9733e410b7c486c035588dfc16c3cc2e','cfa7b445b3faede80b5d96f1c9aa8b424c0dd89e30a8fc10eb45ee6eabf5ad96'];files.extend(w/('zp64c-'+p)for p in('before','after','prototype','prototype-initial'))
_,prior=load_snapshot(out/'round202-after.jsonl');before=json.loads((w/'corpus-before.json').read_text());after=json.loads((w/'corpus-after.json').read_text());changes=json.loads((w/'corpus-changes.json').read_text());contracts=json.loads((w/'corpus-contracts.json').read_text());assert before==prior and len(before)==len(after)==345 and len(changes)==1;assert{key:sum(c[key]for c in changes.values())for key in('bytes','cycles')}==dict(bytes=-24,cycles=-6144)
for source,a in before.items():
 b=after[source];assert a['source_sha256']==b['source_sha256']==digest(source)and a['input_sha256']==b['input_sha256']==input_digest(source);assert a.get('intercepted_calls')==b.get('intercepted_calls');assert verify(a['artifact'],b['artifact'])==contracts[source];assert dict(bytes=b['prg_bytes']-a['prg_bytes'],cycles=b.get('cycles',0)-a.get('cycles',0))==changes.get(source,dict(bytes=0,cycles=0))
 for r in(a,b):assert digest(r['artifact'])==r['prg_sha256'];files.extend(Path(r['artifact']+ext)for ext in('','.asm','.labels','.zpmap.json'))
 for k in('software_stack_written','software_stack_capacity'):assert a.get(k)==b.get(k)
proofpaths={'source':'proof/source-proof.json','ast':'proof/ast-evidence.json','static_negatives':'proof/static-negatives.json','runtime_negatives':'proof/negative-proof.json','corpus_static':'corpus-proof.json','target_bindings':'final-emission.json','original_profiles':'production-profile-emissions.json','impact':'impact/proof.json','vice':'vice/proof.json'};proofs={k:json.loads((w/p).read_text())for k,p in proofpaths.items()};seen=set()
def checkproof(p):
 assert p['status']=='green'
 for file,sha in p['sha256'].items():
  path=Path(file);assert digest(path)==sha,file;files.append(path)
  if path.suffix=='.json'and path.resolve()not in seen:
   seen.add(path.resolve());child=json.loads(path.read_text(encoding='utf-8-sig'))
   if isinstance(child,dict)and'sha256'in child and child.get('status')=='green':checkproof(child)
for name,p in proofs.items():checkproof(p);files.append(w/proofpaths[name])
assert proofs['source']['fresh_source_pairs']==208896 and len(proofs['source']['rows'])==3
assert{r['profile']:r['compiler_after_sha256']for r in proofs['source']['rows']}==dict(byte_branch='8943e2d0e27b6e0db865ad51bb15614a26c4c6e96e1f51aa70e515bfa2ff73b8',byte_nested='8943e2d0e27b6e0db865ad51bb15614a26c4c6e96e1f51aa70e515bfa2ff73b8',byte_compare=compiler[1])
assert proofs['static_negatives']['negative_cases']==17 and proofs['runtime_negatives']['negative_cases']==6 and len(proofs['corpus_static']['rows'])==1;assert proofs['target_bindings']['artifacts']==369 and proofs['target_bindings']['compiler_production_sha256']==compiler[1];assert proofs['original_profiles']['profiles']==20 and proofs['original_profiles']['fresh_timing_calls']==0;assert proofs['impact']['paired_cases']==19 and proofs['vice']['source_cases']==20 and proofs['vice']['steps']==8
assert'1399/1399 tests passed'in(w/'unit-final.log').read_text()and'Ran 14 tests'in(w/'unit-final.log').read_text()and'Ran 4 tests'in(w/'unit-final.log').read_text();assert'All 196 tests passed.'in(w/'targeted-final.log').read_text();assert(w/'host-final.log').read_text().splitlines()[-1]=='host-emulated 230 language pass, 571 language compile-fail, 9 language runtime-fail, 109 smoke cases';assert'74 fixtures'in(w/'sections-run.log').read_text()and not(w/'format.log').read_text()
oldrecord=out/'round202-closed-parameter-alias.json';r202=json.loads(oldrecord.read_text());files.append(oldrecord);matrices=[];reused_calls=0
for group in r202['matrices']:
 rows=[]
 for r in group['rows']:
  match=next(p for p in proofs['original_profiles']['rows']if Path(p['before']).resolve()==next(Path(x['artifact']).resolve()for x in json.loads((Path('build/opt-after/round202')/({'primary':'calls/zeropage-builds.json','default-entry':'controls-after-builds.json','expression-chain':'expressions-after/expression-builds.json','parameters':'xor-after/xor-builds.json','masked':'masked-after/masked-builds.json'}[group['profile']])).read_text())if(x['compiler'],x['workload'])==(r['compiler'],r['workload'])));contract=verify(match['before'],match['after']);assert contract['exact'];reused_calls+=r['cases'];rows.append(dict(compiler=r['compiler'],workload=r['workload'],cases=r['cases'],prg_bytes=[r['prg_bytes'][1]]*2,cycles=[r['cycles'][1]]*2,working_ram=[r['working_ram'][1]]*2,hardware_peak=[r['hardware_peak'][1]]*2,footprints=[r['footprints'][1]]*2,contract=contract,timing_evidence='R202 exact-target reuse; zero fresh R203 native calls'))
 matrices.append(dict(profile=group['profile'],rows=rows))
assert reused_calls==4628
builds=[json.loads((w/d/'byte-builds.json').read_text())for d in('byte-baseline','byte-production')];measurements=[json.loads((w/d/'byte-measurements.json').read_text())for d in('byte-baseline','byte-production')];newrows=[];fresh_calls=0;changed_new=0
from byte_call_protocol import cases
for a,b,x,y in zip(*[d['rows']for d in measurements],*builds,strict=True):
 assert(a['compiler'],a['workload'],a['cases'])==(b['compiler'],b['workload'],b['cases']);assert x['source_sha256']==y['source_sha256']==digest(x['source']);assert[x['compiler_sha256'],y['compiler_sha256']]==compiler;fresh_calls+=b['cases'];images=[Path(r['artifact'])for r in(x,y)];contract=verify(*images);static=a['compiler'].endswith('-static');changed_new+=static
 for p,r in zip(images,(a,b),strict=True):assert digest(p)==r['prg_sha256'];files.extend(Path(str(p)+ext)for ext in('','.asm','.labels','.zpmap.json'))
 assert b['footprint']['prg_bytes']-a['footprint']['prg_bytes']==(-4 if static else 0)and b['metrics']['cycles']-a['metrics']['cycles']==(-49100 if static else 0);working=[r['footprint']['linker']['resident_working_bytes']for r in(a,b)];assert working[1]-working[0]==(-1 if static else 0)
 for k in('software_stack','software_stack_written_high_water','timed_zp_bytes','total_distinct_zp_bytes'):assert a['footprint'][k]==b['footprint'][k]
 assert a['metrics']['peak_hardware_stack_additional_bytes']==b['metrics']['peak_hardware_stack_additional_bytes'];inputs={c.name:c for c in cases(a['workload'])}
 for u,v in zip(a['cases_detail'],b['cases_detail'],strict=True):assert u['name']==v['name']and u['cycles']-v['cycles']==(4*inputs[u['name']].count if static else 0)
 if not static:assert a['footprint']==b['footprint']and a['metrics']==b['metrics']
 newrows.append(dict(compiler=a['compiler'],workload=a['workload'],cases=a['cases'],prg_bytes=[r['footprint']['prg_bytes']for r in(a,b)],cycles=[r['metrics']['cycles']for r in(a,b)],working_ram=working,hardware_peak=[r['metrics']['peak_hardware_stack_additional_bytes']for r in(a,b)],footprints=[r['footprint']for r in(a,b)],contract=contract))
assert fresh_calls==1028 and changed_new==2;matrices.append(dict(profile='byte-parameters',rows=newrows))
for d in('byte-baseline','byte-production'):files.extend(w/d/n for n in('byte-builds.json','byte-measurements.json'))
control_sources=json.loads((out/'round38-corpus-invariants.json').read_text())['saved_control_sources'];assert len(control_sources)==103 and all(before[s]['prg_sha256']==after[s]['prg_sha256']for s in control_sources);sidecarbase=Path('build/opt-after/round137/after-cwd/build/emu');sidecars=[]
for p in sorted(sidecarbase.rglob('*')):
 if p.is_file()and('.zpmod'in p.name or p.suffix.lower()=='.d64'):assert p.read_bytes()==(Path('build/emu')/p.relative_to(sidecarbase)).read_bytes();sidecars.append(str(p.relative_to(sidecarbase)))
assert len(sidecars)==818
sources={}
for row in r202['source_archive']:assert digest(row['source'])==row['sha256']and input_digest(row['source'])==row['input_sha256'];sources[Path(row['source']).resolve()]=(Path(row['source']),row['name'])
for path in[*Path('examples/benchmarks/calls').glob('byte_*.zp64'),Path('tests/fixtures/optimization/readonly_byte_comparisons.zp64')]:sources[path.resolve()]=(path,'source-'+str(path.with_suffix('')).replace('/','-'))
source_rows=[]
for path,name in sources.values():
 target=out/('round203-source-'+name+'.zp64');outputs[target.name]=path.read_text();source_rows.append(dict(name=name,source=str(path),sha256=digest(path),input_sha256=input_digest(path),archived_source=str(target)));files.append(path)
assert len(source_rows)==98
code=[(w/'readonly_parameter_alias-before.zig',Path('src/codegen/tass64/readonly_parameter_alias.zig')),(w/'build-before.zig',Path('build.zig')),*[(None,Path('scripts')/name)for name in('byte_call_protocol.py','run_byte_call_calibration.py','test_byte_call_protocol.py')]];patch=''
for old,current in code:
 patch+=''.join(difflib.unified_diff(old.read_text().splitlines(keepends=True)if old else[],current.read_text().splitlines(keepends=True),fromfile='a/'+str(current)if old else'/dev/null',tofile='b/'+str(current)));outputs['round203-code-'+current.name]=current.read_text();files.append(current)
 if old:files.append(old)
for directory,prefix in[(w,''),(w/'proof','proof-')]:
 for p in sorted(directory.glob('*.py'))+sorted(directory.glob('*.cpp'))+sorted(directory.glob('*.zig')):outputs['round203-'+prefix+p.name]=p.read_text();files.append(p)
for directory in('build/opt-after/round198/native','build/opt-after/round200/bisim','build/opt-after/round201/proof'):files.extend(Path(directory).glob('*.py'))
files.extend(p for p in Path('third_party/peddle').rglob('*')if p.is_file()and p.suffix in('.cpp','.h','.hpp'))
for rel in('unit-final.log','targeted-final.log','host-final.log','cli.log','format.log','sections.log','sections-run.log','section-check.sh','contracts.log','corpus-before.json','corpus-after.json','corpus-changes.json','corpus-contracts.json','impact.log','vice.log','final-emission.log','proof/driver.log','proof/static-negative-driver.log','proof/negative-driver.log','corpus-audit.log','byte-protocol-tests.log','benchmark-build-tests.log','byte-baseline.log','byte-production.log','comparison-build.log'):files.append(w/rel)
prior_primitive=[]
for round_,name in[(197,'register_values.zig'),(198,'dead_cpu_results.zig')]:
 current=Path('src/codegen/tass64')/name;archive=out/('round'+str(round_)+'-code-'+name);assert digest(current)==digest(archive);p=Path('build/opt-after')/('round'+str(round_))/'primitive/proof.json';checkproof(json.loads(p.read_text()));files.extend([p,current,archive]);prior_primitive.append(dict(round=round_,record=str(p),fresh_R203_pairs=0))
_,start=load_snapshot(out/'round137-before.jsonl');assert len(start)==321 and start.keys()<=after.keys()and all(a['input_sha256']==after[s]['input_sha256']for s,a in start.items());overall=dict(common_exact_input_artifacts=321,size_delta=sum(after[s]['prg_bytes']-a['prg_bytes']for s,a in start.items()),cycles_delta=sum(after[s].get('cycles',0)-a.get('cycles',0)for s,a in start.items()));assert overall['size_delta']==-6038 and overall['cycles_delta']==-104262
report=dict(status='green',compiler_before_sha256=compiler[0],compiler_after_sha256=compiler[1],paired_corpus=345,changed=changes,corpus_byte_delta=-24,corpus_cycle_delta=-6144,corpus_data_bytes_reclaimed=6,corpus_instruction_cycles_removed=6144,corpus_branch_page_delta=0,corpus_indexed_page_delta=0,matrices=matrices,profiles_total=24,profiles_changed=2,profiles_unchanged=22,fresh_sampled_protocol_calls_per_compiler=1028,reused_R202_protocol_calls_per_compiler=4628,total_profile_protocol_cases_per_compiler=5656,fresh_source_pairs=208896,fresh_backend_primitive_pairs=0,prior_primitive_evidence=prior_primitive,independent_profile_and_corpus_replays=19,vice_source_cases=20,vice_steps=8,module_placement_prgs_equal=103,module_sidecars_equal=818,combined_rounds137_203=overall,source_archive=source_rows,proofs=proofs,method='Exact matching u8/i8/bool private parameter types and one-byte ordinary allocations extend closed alias mode only. Word-returning word mode and early eligibility retain their existing rules. Adjacent real LDA/A snapshots; full typed widths, global physical references, closed source/CFG/immutable caller lifetimes and actual publications remain. Width1 full aliases stay distinct from width2 low-read aliases. No parser/API/ABI/flag/ZP/stack policy change. Original20 profiles transfer R202 timing/memory through exact final target bytes; only1028 native calls per compiler for4 new byte profiles are fresh. Two static profiles each save4B/49100 protocol cycles/1 working byte; stack images exact. One corpus fixture saves24B/6144cy/6 working bytes. Actual full production host and369 target bindings connect prototypes to production; two source domains execute canonical8943 images and the third executes real productioncfa images. Three69632-pair domains give208896 fresh source checks including actual unsigned/signed/bool formals, typed reads, complete byte/word publications and ordered logical snapshots, raw physical/root CPU/SP, hardware events and mapped RAM. Comparison mode covers every packed byte pair at count1; its4096 supplemental count values alter initial CPU contexts but are not distinct source count inputs. Its55..56-cycle gain reflects one extra branch-page cycle for some values. Source-boundary counters count bytes. Source grids remain D-clear/four rotating SPs. No register/HW masks; pinned Peddle PLA callback omission remains. Zero fresh backend grids and no universal competitor ranking claimed. Public/module/DLL roots, source-owned declarations,98 source archives and original/prior histories retained.',sha256={str(p):digest(p)for p in files})
outputs.update({'round203-byte-parameter-alias.json':json.dumps(report,indent=2)+'\n','round203-implementation.patch':patch,'round203-comparison.md':'# Round203 byte parameter coalescing\n\n'+compare(before,after)})
for phase,rows in(('before',before),('after',after)):
 meta=dict(format='zeropage-optimization-v1',round=203,phase=phase,compiler_sha256=compiler[phase=='after'],timing_model=TIMING_MODEL);outputs['round203-'+phase+'.jsonl']='\n'.join(json.dumps(r,sort_keys=True)for r in[meta,*[rows[s]for s in sorted(rows)]])+'\n'
if '--check'in sys.argv:
 for name,data in outputs.items():assert(out/name).read_text()==data,name
 print('R203 exact record replay green',len(report['sha256']),'hashes',len(source_rows),'source archives',overall)
else:
 for name,data in outputs.items():(out/name).write_text(data)
 print('R203 frozen',len(report['sha256']),'hashes',len(source_rows),'source archives',overall)
