"""Freeze closed inline parameter coalescing with original and prior histories."""
import difflib,json,re,sys
from pathlib import Path
if not __debug__:raise SystemExit('assertions required')
sys.path.insert(0,'scripts');from optimization_report import digest,input_digest,load_snapshot,compare,TIMING_MODEL
sys.path.insert(0,'build/opt-after/round202');from contracts import verify
w=Path('build/opt-after/round202');base=Path('build/opt-after/round201');out=Path('AgentWorking/optimization');files=[Path(__file__)];outputs={}
compiler=[digest(w/('zp64c-'+phase))for phase in('before','after')];assert compiler==['2406a7d7a7c0d4f5bae7dae61cf862d1c371a86494b87fde0ddc6db60e9c74be','72a865a2fef2e8f7e41c42814f5589be9733e410b7c486c035588dfc16c3cc2e'];prototype=digest(w/'zp64c-prototype');assert prototype=='33579f06171734be2cef084f3d6e3922d840db5d643e258472c20e970cfce354';files.extend(w/('zp64c-'+p)for p in('before','after','prototype'))
_,prior=load_snapshot(out/'round201-after.jsonl');before=json.loads((w/'corpus-before.json').read_text());after=json.loads((w/'corpus-after.json').read_text());changes=json.loads((w/'corpus-changes.json').read_text());assert before==prior and len(before)==len(after)==345 and changes=={}
contracts=json.loads((w/'corpus-contracts.json').read_text())
for source,a in before.items():
 b=after[source];assert a['source_sha256']==b['source_sha256']==digest(source)and a['input_sha256']==b['input_sha256']==input_digest(source);assert a['prg_bytes']==b['prg_bytes']and a.get('cycles')==b.get('cycles')and a.get('intercepted_calls')==b.get('intercepted_calls');assert verify(a['artifact'],b['artifact'])==contracts[source]
 for r in(a,b):assert digest(r['artifact'])==r['prg_sha256'];files.extend(Path(r['artifact']+ext)for ext in('','.asm','.labels','.zpmap.json'))
 for k in('software_stack_written','software_stack_capacity'):assert a.get(k)==b.get(k)
proofpaths={'source':'proof/source-proof.json','ast':'proof/ast-evidence.json','static_negatives':'proof/static-negatives.json','runtime_negatives':'proof/negative-proof.json','final_emissions':'final-emission.json','impact':'impact/proof.json','vice':'vice/proof.json'};proofs={name:json.loads((w/rel).read_text())for name,rel in proofpaths.items()};seen=set()
def checkproof(p):
 assert p['status']=='green'
 for file,sha in p['sha256'].items():
  path=Path(file);assert digest(path)==sha,file;files.append(path)
  if path.suffix=='.json'and path.resolve()not in seen:
   seen.add(path.resolve());child=json.loads(path.read_text(encoding='utf-8-sig'))
   if isinstance(child,dict)and'sha256'in child and'status'in child:checkproof(child)
for name,p in proofs.items():checkproof(p);files.append(w/proofpaths[name])
assert proofs['source']['fresh_source_pairs']==278528 and len(proofs['source']['rows'])==4;assert proofs['static_negatives']['negative_cases']==14 and proofs['runtime_negatives']['negative_cases']==6;assert proofs['final_emissions']['artifacts']==365 and proofs['final_emissions']['compiler_measured_sha256']==prototype and proofs['final_emissions']['compiler_production_sha256']==compiler[1];assert proofs['impact']['paired_cases']==36 and proofs['vice']['source_cases']==10 and proofs['vice']['steps']==4
assert'1394/1394 tests passed'in(w/'unit.log').read_text()and'Ran 14 tests'in(w/'unit.log').read_text()and'All 191 tests passed.'in(w/'targeted-final.log').read_text();assert(w/'host-final.log').read_text().splitlines()[-1]=='host-emulated 230 language pass, 571 language compile-fail, 9 language runtime-fail, 109 smoke cases';assert'74 fixtures'in(w/'sections-run.log').read_text()and not(w/'format.log').read_text()
matrices=[];changed_profiles=sampled=0
from call_calibration_protocol import cases as primary_cases
from parameter_alias_protocol import cases as parameter_cases
for group,measure,build in [('primary','calls/zeropage-measurements.json','calls/zeropage-builds.json'),('default-entry','controls-measurements.json','controls-after-builds.json'),('expression-chain','expressions-after/expression-measurements.json','expressions-after/expression-builds.json'),('parameters','xor-after/xor-measurements.json','xor-after/xor-builds.json'),('masked','masked-after/masked-measurements.json','masked-after/masked-builds.json')]:
 measurements=[json.loads((d/measure).read_text())for d in(base,w)];builds=[json.loads((d/build).read_text())for d in(base,w)];rows=[];files.extend(d/f for d in(base,w)for f in(measure,build));assert all(m['status']=='green'for m in measurements)
 for a,b,x,y in zip(*[d['rows']for d in measurements],*builds,strict=True):
  assert(a['compiler'],a['workload'],a['cases'])==(b['compiler'],b['workload'],b['cases']);assert x['source_sha256']==y['source_sha256']==digest(x['source']);assert[x['compiler_sha256'],y['compiler_sha256']]==compiler;sampled+=b['cases'];images=[Path(r['artifact'])for r in(x,y)];contract=verify(*images)
  for image,r in zip(images,(a,b),strict=True):assert r['prg_sha256']==digest(image)
  files.extend(Path(str(im)+ext)for im in images for ext in('','.asm','.labels','.zpmap.json'))
  size=b['footprint']['prg_bytes']-a['footprint']['prg_bytes'];cycles=b['metrics']['cycles']-a['metrics']['cycles'];changed=bool(size or cycles);changed_profiles+=changed;isnested=a['workload']=='nested';assert size==((-16 if isnested else -8)if changed else 0)
  if changed:assert(a['compiler'],a['workload'])in[('zeropage-static','nested'),('zeropage-xor-direct-static','xor'),('zeropage-xor-addition-static','leaf'),('zeropage-masked-static','leaf')];assert cycles==(-171264 if isnested else -1800)
  for k in('software_stack','total_distinct_zp_bytes','timed_zp_bytes','software_stack_written_high_water'):assert a['footprint'][k]==b['footprint'][k]
  working=[m['footprint']['linker']['resident_working_bytes']for m in(a,b)];assert working[1]-working[0]==((-4 if isnested else -2)if changed else 0);assert contract['allocated_bytes_reclaimed']==working[0]-working[1];assert a['metrics']['peak_hardware_stack_additional_bytes']==b['metrics']['peak_hardware_stack_additional_bytes']
  inputs={c.name:c for c in(parameter_cases(a['workload'])if a['workload']=='xor'else primary_cases(a['workload']))}
  for u,v in zip(a['cases_detail'],b['cases_detail'],strict=True):assert u['name']==v['name']and u['cycles']-v['cycles']==((16*inputs[u['name']].count if isnested else 8)if changed else 0)
  if not changed:assert a['footprint']==b['footprint']and a['metrics']==b['metrics']
  rows.append(dict(compiler=a['compiler'],workload=a['workload'],cases=a['cases'],prg_bytes=[m['footprint']['prg_bytes']for m in(a,b)],cycles=[m['metrics']['cycles']for m in(a,b)],working_ram=working,hardware_peak=[m['metrics']['peak_hardware_stack_additional_bytes']for m in(a,b)],footprints=[m['footprint']for m in(a,b)],contract=contract))
 matrices.append(dict(profile=group,rows=rows))
assert changed_profiles==4 and sampled==4628
controls=json.loads((out/'round38-corpus-invariants.json').read_text())['saved_control_sources'];assert len(controls)==103 and all(before[s]['prg_sha256']==after[s]['prg_sha256']for s in controls)
sidecarbase=Path('build/opt-after/round137/after-cwd/build/emu');sidecars=[]
for p in sorted(sidecarbase.rglob('*')):
 if p.is_file()and('.zpmod'in p.name or p.suffix.lower()=='.d64'):assert p.read_bytes()==(Path('build/emu')/p.relative_to(sidecarbase)).read_bytes();sidecars.append(str(p.relative_to(sidecarbase)))
assert len(sidecars)==818
previous=json.loads((out/'round201-post-inline-cleanup.json').read_text())['source_archive'];source_rows=[]
for r in previous:
 assert digest(r['source'])==r['sha256']and input_digest(r['source'])==r['input_sha256'];target=out/('round202-source-'+r['name']+'.zp64');outputs[target.name]=Path(r['source']).read_text();source_rows.append(dict(r,archived_source=str(target)));files.append(Path(r['source']))
assert len(source_rows)==93
patch=''
for name in('scalar_purity.zig','readonly_parameter_alias.zig','pipeline.zig'):
 current=Path('src/codegen/tass64')/name;old=w/(Path(name).stem+'-before.zig');assert old.exists()or name=='scalar_purity.zig';patch+=''.join(difflib.unified_diff(old.read_text().splitlines(keepends=True)if old.exists()else[],current.read_text().splitlines(keepends=True),fromfile='a/'+str(current)if old.exists()else'/dev/null',tofile='b/'+str(current)));outputs['round202-code-'+name]=current.read_text();files.append(current)
 if old.exists():files.append(old)
for directory,prefix in[(w,''),(w/'proof','proof-')]:
 for p in sorted(directory.glob('*.py'))+sorted(directory.glob('*.cpp'))+sorted(directory.glob('*.zig')):outputs['round202-'+prefix+p.name]=p.read_text();files.append(p)
for rel in('unit.log','targeted-final.log','purity-unit.log','alias-unit.log','host-final.log','cli.log','format.log','sections.log','sections-run.log','section-check.sh','contracts.log','corpus-before.json','corpus-after.json','corpus-changes.json','corpus-contracts.json','impact.log','vice.log','measure.log','final-emission.log','proof/driver.log','proof/negative-driver.log','proof/static-negative-driver.log'):files.append(w/rel)
# Retain the unchanged primitive records without counting them as fresh grids.
primitive=[]
for round_,name in[(197,'register_values.zig'),(198,'dead_cpu_results.zig')]:
 current=Path('src/codegen/tass64')/name;archive=out/('round'+str(round_)+'-code-'+name);assert digest(current)==digest(archive);p=Path('build/opt-after')/('round'+str(round_))/'primitive/proof.json';checkproof(json.loads(p.read_text()));files.extend([p,current,archive]);primitive.append(dict(round=round_,record=str(p),fresh_R202_pairs=0))
_,start=load_snapshot(out/'round137-before.jsonl');assert len(start)==321 and start.keys()<=after.keys()and all(a['input_sha256']==after[s]['input_sha256']for s,a in start.items());overall=dict(common_exact_input_artifacts=321,size_delta=sum(after[s]['prg_bytes']-a['prg_bytes']for s,a in start.items()),cycles_delta=sum(after[s].get('cycles',0)-a.get('cycles',0)for s,a in start.items()));assert overall['size_delta']==-6014 and overall['cycles_delta']==-98118
report=dict(status='green',compiler_before_sha256=compiler[0],compiler_after_sha256=compiler[1],compiler_measured_prototype_sha256=prototype,paired_corpus=345,changed=changes,corpus_byte_delta=0,corpus_cycle_delta=0,matrices=matrices,profiles_changed=4,profiles_unchanged=16,sampled_protocol_calls_per_compiler=sampled,fresh_source_pairs=278528,fresh_backend_primitive_pairs=0,prior_primitive_evidence=primitive,independent_profile_replays=36,vice_source_cases=10,vice_steps=4,module_placement_prgs_equal=103,module_sidecars_equal=818,combined_rounds137_202=overall,source_archive=source_rows,proofs=proofs,method='Final bounded closed-CFG private word parameter alias pass; early behavior preserved. Source scalar effect closure permits mutable locals and acyclic nested pure calls, while exact machine reference/entry/write/escape closure protects actual caller storage. Only ordinary standalone word allocations are reclaimed; complete logical words and actual high-byte publications remain even under low-byte read masks. Typed acyclic alias paths support aliases whose intermediary storage is removed. No source/API/ABI/flag/ZP/stack policy changes. Source proof executes prototype images;365 exact production PRG/ASM/label/map bindings and independent production full host/profile/VICE gates transfer those proofs. Four static profiles save code and working RAM; sixteen profiles and345 corpus remain exact. Fresh278528 source oracle pairs check actual typed reads, publications, ordered full logical snapshots, raw physical/root CPU/SP, all hardware events and mapped RAM. D-clear source arithmetic, four rotating SPs; no register or hardware masks. Source-boundary counters count bytes. Pinned Peddle PLA dummy-read callback gap remains. No fresh backend primitive pairs or equal-ZP-budget competitor ranking claimed.',sha256={str(p):digest(p)for p in files})
outputs.update({'round202-closed-parameter-alias.json':json.dumps(report,indent=2)+'\n','round202-implementation.patch':patch,'round202-comparison.md':'# Round202 closed inline parameter coalescing\n\n'+compare(before,after)})
for phase,rows in(('before',before),('after',after)):
 meta=dict(format='zeropage-optimization-v1',round=202,phase=phase,compiler_sha256=compiler[phase=='after'],timing_model=TIMING_MODEL);outputs['round202-'+phase+'.jsonl']='\n'.join(json.dumps(r,sort_keys=True)for r in[meta,*[rows[s]for s in sorted(rows)]])+'\n'
if '--check'in sys.argv:
 for name,data in outputs.items():assert(out/name).read_text()==data,name
 print('R202 exact record replay green',len(report['sha256']),'hashes',len(source_rows),'source archives',overall)
else:
 for name,data in outputs.items():(out/name).write_text(data)
 print('R202 frozen',len(report['sha256']),'hashes',len(source_rows),'source archives',overall)
