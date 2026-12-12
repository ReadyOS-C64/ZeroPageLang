"""Freeze late closed-CFG inlining, preserving exact prior/original measurements."""
import difflib,json,re,sys
from pathlib import Path
if not __debug__:raise SystemExit('assertions required')
sys.path.insert(0,'scripts');from optimization_report import digest,input_digest,load_snapshot,compare,TIMING_MODEL
sys.path.insert(0,'build/opt-after/round200');from contracts import verify
w=Path('build/opt-after/round200');out=Path('AgentWorking/optimization');outputs={};files=[Path(__file__)]
compiler=[digest(w/('zp64c-'+ph))for ph in('before','after')];assert compiler==['169e24fcffd8726e887f3c169617ea3dacbe530a27eb6510d98faa2e1e2fc32e','9436dbae1160c933969eafd3314e5bc9ceee6022bcf5722f43f849f82c2e2789'];files.extend(w/('zp64c-'+ph)for ph in('before','after'))
_,prior=load_snapshot(out/'round198-after.jsonl');before=json.loads((w/'corpus-before.json').read_text());after=json.loads((w/'corpus-after.json').read_text());contracts=json.loads((w/'corpus-contracts.json').read_text());changes=json.loads((w/'corpus-changes.json').read_text());assert before==prior and len(before)==len(after)==345 and len(changes)==21
assert {k:sum(r[k]for r in changes.values())for k in('bytes','cycles')}==dict(bytes=-164,cycles=-20114)
for s,a in before.items():
 b=after[s];assert a['source_sha256']==b['source_sha256']==digest(s)and a['input_sha256']==b['input_sha256']==input_digest(s);assert a.get('intercepted_calls')==b.get('intercepted_calls');assert verify(a['artifact'],b['artifact'])==contracts[s]
 for r in(a,b):
  assert digest(r['artifact'])==r['prg_sha256'];files.extend(Path(r['artifact']+ext)for ext in('','.asm','.labels','.zpmap.json'))
 assert dict(bytes=b['prg_bytes']-a['prg_bytes'],cycles=b.get('cycles',0)-a.get('cycles',0))==changes.get(s,dict(bytes=0,cycles=0))
 for field in('software_stack_written','software_stack_capacity'):assert a.get(field)==b.get(field)
proofpaths={'sources':'bisim/profiles.json','structural_corpus':'bisim/corpus-audit.json','static_negatives':'bisim/static-negatives.json','runtime_negatives':'bisim/negatives/proof.json','primitive':'primitive/proof.json','corpus_replay':'impact/proof.json','vice':'vice/proof.json'};proofs={k:json.loads((w/p).read_text())for k,p in proofpaths.items()}
for name,p in proofs.items():
 assert p['status']=='green'
 for file,sha in p['sha256'].items():assert digest(file)==sha,(name,file)
 files.append(w/proofpaths[name])
assert proofs['sources']['fresh_paired_cases']==487424 and len(proofs['sources']['rows'])==7 and len(proofs['sources']['unchanged'])==13
assert proofs['structural_corpus']['bound']==21 and proofs['static_negatives']['negative_cases']==23 and proofs['runtime_negatives']['negative_cases']==4
assert proofs['primitive']['paired_cases']==196608 and proofs['corpus_replay']['paired_cases']==21
assert proofs['corpus_replay']['instruction_cycles_removed']==22452 and proofs['corpus_replay']['branch_page_delta']==2338 and proofs['corpus_replay']['indexed_page_delta']==0
assert proofs['vice']['source_cases']==10 and proofs['vice']['steps']==4
assert '1381/1381 tests passed'in(w/'unit.log').read_text()and'Ran 14 tests'in(w/'unit.log').read_text();assert'All 173 tests passed.'in(w/'targeted-final.log').read_text()
assert (w/'host.log').read_text().splitlines()[-1]=='host-emulated 230 language pass, 571 language compile-fail, 9 language runtime-fail, 109 smoke cases'
assert '74 fixtures'in(w/'sections-run.log').read_text()and not(w/'format.log').read_text()
matrices=[];changed_profiles=0;sampled=0;profile_sources=[]
base=Path('build/opt-after/round198');final=json.loads((base/'final-emission.json').read_text());assert final['status']=='green'and final['compiler_final_sha256']==compiler[0];files.append(base/'final-emission.json')
for group,measure,build in [('primary','calls/zeropage-measurements.json','calls/zeropage-builds.json'),('default-entry','controls-measurements.json','controls-after-builds.json'),('expression-chain','expressions-after/expression-measurements.json','expressions-after/expression-builds.json'),('parameters','xor-after/xor-measurements.json','xor-after/xor-builds.json'),('masked','masked-after/masked-measurements.json','masked-after/masked-builds.json')]:
 measurements=[json.loads((d/measure).read_text())for d in(base,w)];builds=[json.loads((d/build).read_text())for d in(base,w)];rows=[];files.extend(d/f for d in(base,w)for f in(measure,build));assert all(m['status']=='green'for m in measurements)
 for a,b,x,y in zip(*[d['rows']for d in measurements],*builds,strict=True):
  assert(a['compiler'],a['workload'],a['cases'])==(b['compiler'],b['workload'],b['cases']);assert x['source_sha256']==y['source_sha256']==digest(x['source']);assert y['compiler_sha256']==compiler[1];assert x['compiler_sha256']==final['compiler_measured_sha256'];sampled+=b['cases'];profile_sources.append(x['source']);images=[Path(r['artifact'])for r in(x,y)];contract=verify(*images)
  for im,r in zip(images,(a,b),strict=True):assert r['prg_sha256']==digest(im)
  files.extend(Path(str(im)+ext)for im in images for ext in('','.asm','.labels','.zpmap.json'))
  byte_delta=b['footprint']['prg_bytes']-a['footprint']['prg_bytes'];cycle_delta=b['metrics']['cycles']-a['metrics']['cycles'];changed=bool(byte_delta or cycle_delta);changed_profiles+=changed;assert byte_delta==(-4 if changed else 0)
  if changed:assert cycle_delta==(-128448 if a['workload']=='nested'else-2700)
  for field in('software_stack','total_distinct_zp_bytes','timed_zp_bytes','software_stack_written_high_water'):assert a['footprint'][field]==b['footprint'][field]
  assert a['footprint']['linker']['resident_working_bytes']==b['footprint']['linker']['resident_working_bytes']
  assert b['metrics']['peak_hardware_stack_additional_bytes']-a['metrics']['peak_hardware_stack_additional_bytes']==(-2 if changed else 0)
  from call_calibration_protocol import cases as primary_cases
  from parameter_alias_protocol import cases as parameter_cases
  inputs={c.name:c for c in(parameter_cases(a['workload'])if a['workload']=='xor'else primary_cases(a['workload']))}
  for u,v in zip(a['cases_detail'],b['cases_detail'],strict=True):assert u['name']==v['name'] and u['cycles']-v['cycles']==(12*(inputs[u['name']].count if a['workload']=='nested'else 1)if changed else 0)
  if not changed:assert images[0].read_bytes()==images[1].read_bytes()and a['footprint']==b['footprint']and a['metrics']==b['metrics']
  rows.append(dict(compiler=a['compiler'],workload=a['workload'],cases=a['cases'],prg_bytes=[d['footprint']['prg_bytes']for d in(a,b)],cycles=[d['metrics']['cycles']for d in(a,b)],hardware_peak=[d['metrics']['peak_hardware_stack_additional_bytes']for d in(a,b)],working_ram=[d['footprint']['linker']['resident_working_bytes']for d in(a,b)],footprints=[d['footprint']for d in(a,b)],contract=contract))
 matrices.append(dict(profile=group,rows=rows))
assert changed_profiles==7 and sampled==4628
control_sources=json.loads((out/'round38-corpus-invariants.json').read_text())['saved_control_sources'];assert len(control_sources)==103 and all(before[s]['prg_sha256']==after[s]['prg_sha256']for s in control_sources)
sidecars=[];sidecarbase=Path('build/opt-after/round137/after-cwd/build/emu')
for p in sorted(sidecarbase.rglob('*')):
 if p.is_file()and('.zpmod'in p.name or p.suffix.lower()=='.d64'):
  assert p.read_bytes()==(Path('build/emu')/p.relative_to(sidecarbase)).read_bytes();sidecars.append(str(p.relative_to(sidecarbase)))
assert len(sidecars)==818
# Original frozen scalar/source inputs remain unchanged, including imports.
previous=json.loads((out/'round198-dead-cpu-results.json').read_text())['source_archive'];sources={}
def add(path,name):
 path=Path(path)
 if path.resolve()in sources:return
 sources[path.resolve()]=(path,name)
 for imported in re.findall(r'@import\s*\(\s*"([^"\n]+)"\s*\)',path.read_text()):
  child=path.parent/imported
  if child.suffix=='.zp64'and child.is_file():add(child,'import-'+str(child).replace('/','-'))
for r in previous:assert digest(r['source'])==r['sha256']and input_digest(r['source'])==r['input_sha256'];add(r['source'],r['name'])
for s in sorted(set(changes)|set(profile_sources)):add(s,'source-'+str(Path(s).with_suffix('')).replace('/','-'))
source_rows=[]
for path,name in sources.values():
 target=out/('round200-source-'+name+'.zp64');outputs[target.name]=path.read_text();source_rows.append(dict(name=name,source=str(path),sha256=digest(path),input_sha256=input_digest(path),archived_source=str(target)));files.append(path)
code=[(w/'single_call_leaf-before.zig',Path('src/codegen/tass64/single_call_leaf.zig')),(w/'pipeline-before.zig',Path('src/codegen/tass64/pipeline.zig'))];patch=''
for old,new in code:
 patch+=''.join(difflib.unified_diff(old.read_text().splitlines(keepends=True),new.read_text().splitlines(keepends=True),fromfile='a/'+str(new),tofile='b/'+str(new)));files.extend([old,new]);outputs['round200-code-'+new.name]=new.read_text()
for directory,prefix in[(w,''),(w/'bisim','bisim-'),(w/'primitive','primitive-')]:
 for p in sorted(directory.glob('*.py'))+sorted(directory.glob('*.cpp')):
  outputs['round200-'+prefix+p.name]=p.read_text();files.append(p)
for rel in('unit.log','unit-test-shim.zig','host.log','targeted-final.log','format.log','cli.log','sections.log','sections-run.log','section-check.sh','contracts.log','corpus-before.json','corpus-after.json','corpus-changes.json','corpus-contracts.json','impact.log','primitive.log','bisim/profiles-final.log','bisim/runtime-negatives.log','bisim/static-negatives.log','bisim/corpus-audit.log','vice.log'):files.append(w/rel)
_,start=load_snapshot(out/'round137-before.jsonl');assert len(start)==321 and start.keys()<=after.keys()and all(a['input_sha256']==after[s]['input_sha256']for s,a in start.items());overall=dict(common_exact_input_artifacts=321,size_delta=sum(after[s]['prg_bytes']-a['prg_bytes']for s,a in start.items()),cycles_delta=sum(after[s].get('cycles',0)-a.get('cycles',0)for s,a in start.items()))
report=dict(status='green',compiler_before_sha256=compiler[0],compiler_after_sha256=compiler[1],paired_corpus=345,changed=changes,corpus_byte_delta=-164,corpus_cycle_delta=-20114,corpus_instruction_cycles_removed=22452,corpus_branch_page_delta=2338,corpus_indexed_page_delta=0,corpus_data_bytes_reclaimed=0,matrices=matrices,profiles_changed=7,profiles_unchanged=13,sampled_protocol_calls_per_compiler=sampled,fresh_source_pairs=487424,all_status_primitive_pairs=196608,independent_corpus_replays=21,vice_source_cases=10,vice_steps=4,module_placement_prgs_equal=103,module_sidecars_equal=818,combined_rounds137_200=overall,source_archive=source_rows,proofs=proofs,method='Final-pipeline private static single-call closed-CFG inlining removes only one JSR/final RTS per body. Public/configured/module/placement/native/image/hardware observers remain roots/barriers. Early inliner unchanged. All source/body/data tokens and widths/claims persist. Seven changed source domains use exact instruction/raw CPU/full-word/data-event/precise erased-return-cell bisimulation; thirteen unchanged profiles transfer exact PRG/ASM/labels without adding fresh counts. All21 changed broader fixtures have independent golden assertion/opcode/cycle replay plus typed whole-text/static-data geometry certificates. This broader replay does not assert raw equality of relocated pointer bits or unused speculative fetches. A stricter experimental corpus bisimulator is retained as incomplete diagnostic work, excluded from accepted proof counts; its pointer-representation/unused-fetch limitations do not replace those accepted layers. All-status primitive equivalence has no source decimal-domain claim; source arithmetic grids are D-clear. Pinned Peddle PLA omits a dummy-read callback. Timing excludes host-intercepted calls and C64 bus/ROM effects; VICE separately executes both conventions. Working/static RAM, ZP, SW written/reserved bytes remain unchanged; seven benchmark HW peaks fall2B. Two broader tic-tac-toe variants are slower from branch placement, disclosed. No new language setting, CLI flag, or competitor reranking.',sha256={str(p):digest(p)for p in files})
outputs.update({'round200-late-closed-inline.json':json.dumps(report,indent=2)+'\n','round200-implementation.patch':patch,'round200-comparison.md':'# Round200 late closed-CFG single-call inlining\n\n'+compare(before,after)})
for phase,rows in(('before',before),('after',after)):
 meta=dict(format='zeropage-optimization-v1',round=200,phase=phase,compiler_sha256=compiler[phase=='after'],timing_model=TIMING_MODEL)
 outputs['round200-'+phase+'.jsonl']='\n'.join(json.dumps(r,sort_keys=True)for r in[meta,*[rows[s]for s in sorted(rows)]])+'\n'
if '--check'in sys.argv:
 for name,data in outputs.items():assert(out/name).read_text()==data,name
 print('R200 exact record replay green',len(report['sha256']),'hashes',len(source_rows),'source archives',overall)
else:
 for name,data in outputs.items():(out/name).write_text(data)
 print('R200 frozen',len(report['sha256']),'hashes',len(source_rows),'source archives',overall)
