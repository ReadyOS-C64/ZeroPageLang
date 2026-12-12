"""Freeze measured R177 evidence; replay must reproduce every durable output."""
import difflib,json,re,sys
from pathlib import Path
if not __debug__:raise SystemExit('Verification requires assertions')
sys.path.insert(0,'scripts')
from optimization_report import load_snapshot,digest,input_digest,TIMING_MODEL,compare
sys.path.insert(0,'build/opt-after/round177');from contracts import verify
w=Path('build/opt-after/round177');out=Path('AgentWorking/optimization')
before=json.loads((w/'corpus-before.json').read_text());after=json.loads((w/'corpus-after.json').read_text());assert len(before)==len(after)==344 and before.keys()==after.keys()
meta,prior=load_snapshot(out/'round176-after.jsonl');assert before==prior and meta['compiler_sha256']==digest(w/'zp64c-before') and digest(w/'zp64c-after')==digest(Path('zig-out/bin/zp64c'))
def storage(m):return [(s['owner'],s['kind'],s['size'],s['labels']) for s in m['sections'] if s['kind']!='code']
def low_symbols(p):return {m[2]:int(m[1],16) for line in Path(str(p)+'.labels').read_text().splitlines() if(m:=re.fullmatch(r'al ([0-9a-fA-F]+) \.(.+)',line)) and int(m[1],16)<256}
contracts=json.loads((w/'corpus-contracts.json').read_text());changes={}
for source,a in before.items():
 b=after[source];assert a['input_sha256']==b['input_sha256']==input_digest(Path(source)) and a['source_sha256']==b['source_sha256']==digest(Path(source))
 assert a.get('intercepted_calls')==b.get('intercepted_calls')
 for row in(a,b):assert digest(Path(row['artifact']))==row['prg_sha256']
 maps=[json.loads(Path(r['artifact']+'.zpmap.json').read_text()) for r in(a,b)];assert maps[0].get('zero_page')==maps[1].get('zero_page')
 assert low_symbols(a['artifact'])==low_symbols(b['artifact'])
 assert contracts[source]==verify(a['artifact'],b['artifact'])
 labels=[re.findall(r'^(\w+):$',Path(r['artifact']+'.asm').read_text(),re.M) for r in(a,b)];from shift_audit import audit as shift_audit
 shifted=shift_audit(Path(a['artifact']+'.asm').read_text(),Path(b['artifact']+'.asm').read_text());assert labels[1]==[name for name in labels[0] if name not in shifted['removed_labels']]
 assert a.get('software_stack_capacity')==b.get('software_stack_capacity')
 if 'static_frame_bytes' in a:assert a['static_frame_bytes']-b['static_frame_bytes']==contracts[source]['allocation_proof']['reclaimed_bytes']
 for key in('software_stack_written','hardware_stack_peak'):
  if key in a:assert b[key]<=a[key]
 delta=dict(bytes=b['prg_bytes']-a['prg_bytes'],cycles=b.get('cycles',0)-a.get('cycles',0));assert all(v<=0 for v in delta.values()),(source,delta)
 if a['prg_sha256']!=b['prg_sha256'] or any(delta.values()):changes[source]=delta
assert changes==json.loads((w/'corpus-changes.json').read_text())
assert all(c['allocation_proof']['reclaimed_cells']==0 and c['allocation_proof']['reclaimed_bytes']==0 for c in contracts.values())
assert all(c['removed_stores']==0 for c in contracts.values())
control_sources=json.loads((out/'round38-corpus-invariants.json').read_text())['saved_control_sources'];assert len(control_sources)==103 and all(before[s]['prg_sha256']==after[s]['prg_sha256'] for s in control_sources)
sidecars=[];base=Path('build/opt-after/round137/after-cwd/build/emu')
for p in sorted(base.rglob('*')):
 if p.is_file() and('.zpmod' in p.name or p.suffix.lower()=='.d64'):
  assert p.read_bytes()==(Path('build/emu')/p.relative_to(base)).read_bytes();sidecars.append(str(p.relative_to(base)))
assert len(sidecars)==818
matrices=[];matrix_files=[]
for profile,left,right,leftbuild,rightbuild in(
 ('primary',Path('build/opt-after/round176/calls/zeropage-measurements.json'),w/'calls/zeropage-measurements.json',Path('build/opt-after/round176/calls/zeropage-builds.json'),w/'calls/zeropage-builds.json'),
 ('default-entry',Path('build/opt-after/round176/controls-measurements.json'),w/'controls-measurements.json',w/'controls-before-builds.json',w/'controls-after-builds.json'),
 ('expression-chain',Path('build/opt-after/round176/expressions-after/expression-measurements.json'),w/'expressions-after/expression-measurements.json',Path('build/opt-after/round176/expressions-after/expression-builds.json'),w/'expressions-after/expression-builds.json')):
 matrix_files.extend((left,right,leftbuild,rightbuild));metrics=[json.loads(p.read_text()) for p in(left,right)];builds=[json.loads(p.read_text()) for p in(leftbuild,rightbuild)];rows=[]
 assert all(m['status']=='green' for m in metrics) and metrics[0]['runner_sha256']==metrics[1]['runner_sha256']==digest(Path('build/opt-after/round151/calibration-peddle-built.dylib'))
 assert metrics[1]['manifest_sha256']==digest(rightbuild)
 for a,b,x,y in zip(metrics[0]['rows'],metrics[1]['rows'],*builds,strict=True):
  assert (a['compiler'],a['workload'],a['cases'])==(b['compiler'],b['workload'],b['cases']) and x['source_sha256']==y['source_sha256']
  for m,build,phase in((a,x,'before'),(b,y,'after')):
   assert build['compiler_sha256']==digest(w/('zp64c-'+phase)) and m['prg_sha256']==build['files']['workload.prg']==digest(Path(build['artifact'])) and digest(Path(build['source']))==build['source_sha256']
  contract=verify(x['artifact'],y['artifact']);assert contract['removed_stores']==0
  for key in('software_stack','total_distinct_zp_bytes','timed_zp_bytes'):assert a['footprint'][key]==b['footprint'][key]
  assert a['footprint']['linker']['resident_working_bytes']-b['footprint']['linker']['resident_working_bytes']==contract['allocation_proof']['reclaimed_bytes']
  assert b['footprint']['software_stack_written_high_water']<=a['footprint']['software_stack_written_high_water']
  assert a['metrics']['peak_hardware_stack_additional_bytes']==b['metrics']['peak_hardware_stack_additional_bytes']
  assert b['footprint']['prg_bytes']<=a['footprint']['prg_bytes'] and b['metrics']['cycles']<=a['metrics']['cycles']
  for l,r in zip(a['cases_detail'],b['cases_detail'],strict=True):assert l['name']==r['name'] and r['cycles']<=l['cycles']
  rows.append(dict(compiler=a['compiler'],workload=a['workload'],cases=a['cases'],prg_bytes=[m['footprint']['prg_bytes'] for m in(a,b)],cycles=[m['metrics']['cycles'] for m in(a,b)],hardware_peak=[m['metrics']['peak_hardware_stack_additional_bytes'] for m in(a,b)],working_ram=[m['footprint']['linker']['resident_working_bytes'] for m in(a,b)],software_written=[m['footprint']['software_stack_written_high_water'] for m in(a,b)],software_reservation=[m['footprint']['software_stack'] for m in(a,b)],timed_zp=[m['footprint']['timed_zp_bytes'] for m in(a,b)],store_contract=verify(x['artifact'],y['artifact'])))
 assert len(rows)==(2 if profile=='expression-chain' else 6);matrices.append(dict(profile=profile,rows=rows))
proof_paths=dict(native='native/proof.json',placements='native/placements-proof.json',words='native/words-proof.json',locals='native/locals-proof.json',contexts='native/contexts-proof.json',overflow='native/overflow-proof.json',actual_main='native/main-contexts-proof.json',assignment_mutations='native/storage-mutations/proof.json',raw='raw/proof.json',public_examples='public/proof.json',public_boundaries='public/boundaries-proof.json',bridge_mutations='native/bridge-mutations/proof.json',hardware_mutations='native/hardware-mutations/proof.json',shift_mutations='native/audit-mutations/proof.json',benchmark_layout='benchmark-layout-proof.json',vice='vice/results.json',calibration='calibration/proof.json',host_cost='host-cost.json')
proofs={k:json.loads((w/v).read_text()) for k,v in proof_paths.items()}
for name,p in proofs.items():
 if name!='host_cost':assert p['status']=='green'
 for filename,sha in p['sha256'].items():assert digest(Path(filename))==sha,(name,filename)
legacy=('native','placements','words','locals','contexts')
for name,count in dict(native=974848,placements=417792,words=4128768,locals=458752,contexts=417792).items():assert proofs[name]['paired_calls']==count
fresh=sum(row['observed']['freshly_executed_pairs'] for name in legacy for row in proofs[name]['rows'])
identity=sum(row['observed']['identity_proved_pairs'] for name in legacy for row in proofs[name]['rows'])
assert (fresh,identity)==(0,6397952)
for family in legacy:
 for row in proofs[family]['rows']:
  p=row['observed'];assert p['cycles'][0]==p['cycles'][1] and p['dead_frame_byte_differences']==0 and p['reused_binary_oracles']==p['cases']
assert proofs['raw']['paired_cases']==8388608 and proofs['raw']['decimal_cases']==4194304
assert proofs['public_examples']['paired_cases']==1064960 and len(proofs['public_examples']['rows'])==16
public_rows=[];public_fresh=public_identity=0
for row in proofs['public_examples']['rows']:
 observed=row['observed'];bounded=row['profile']=='bounded';assert observed['gain_range']==([6,6] if bounded else [0,0]) and observed['dead_frame_byte_differences']==0
 public_fresh+=observed['freshly_executed_pairs'];public_identity+=observed['identity_proved_pairs']
 convention=row['convention'];prg=(123 if convention=='static' else 318) if bounded else(121 if convention=='static' else 316);assert row['prg_bytes']==[prg,prg-3 if bounded else prg]
 images=[w/'public'/(row['profile']+'-'+convention+'-'+phase+'.prg') for phase in('before','after')]
 maps=[json.loads(Path(str(image)+'.zpmap.json').read_text()) for image in images];assert storage(maps[0])==storage(maps[1])
 contract=verify(*images);assert contract['allocation_proof']['shift']['bounded_packet_rewrites']==int(bounded) and contract['allocation_proof']['reclaimed_bytes']==0 and contract['removed_stores']==0
 working=sum(s['size'] for s in maps[1]['sections'] if s['kind'] in('static_frame','scratch','data','bss','return_slot'));assert working==(9 if convention=='static' else 12)
 cycles=[v/observed['cases'] for v in observed['cycles']]
 if row['scope']=='public-entry':assert cycles==(([50,44] if convention=='static' else [297,291] if row['prefix']==253 else [291,285]) if bounded else([45.5,45.5] if convention=='static' else[292.5,292.5]if row['prefix']==253 else[286.5,286.5]))
 else:assert observed['peak']==([5,5] if convention=='static' else [9,9])
 public_rows.append(dict(**row,mean_cycles=cycles,cycle_improvement_percent=100*(1-cycles[1]/cycles[0]),resident_working_bytes=[working]*2,software_reserved_bytes=0 if convention=='static' else 256,contract=contract))
assert (public_fresh,public_identity)==(532480,532480)
assert proofs['shift_mutations']['mutation_cases']==9 and proofs['hardware_mutations']['mutation_cases']==1 and proofs['hardware_mutations']['hardware_protocol_checks']==8 and proofs['bridge_mutations']['mutation_cases']==2 and proofs['assignment_mutations']['mutation_cases']==2
assert proofs['actual_main']['paired_cases']==16 and proofs['overflow']['paired_cases']==12 and proofs['public_boundaries']['paired_cases']==4 and proofs['benchmark_layout']['paired_cases']==15 and proofs['calibration']['cases']==626 and proofs['vice']['steps']==2
assert (w/'native/final-suite.log').read_text().splitlines()==[name+' passed' for name in('run','placements','words','locals','contexts','overflow','main-contexts')]
assert '1231/1231 tests passed' in(w/'unit-final.log').read_text() and 'Ran 14 tests' in(w/'unit-final.log').read_text()
assert (w/'host-final.log').read_text().splitlines()[-1]=='host-emulated 229 language pass, 571 language compile-fail, 9 language runtime-fail, 109 smoke cases'
assert '74 fixtures' in(w/'sections-final.log').read_text()
for family in('words','locals'):
 for profile in('known','relative'):assert digest(w/'native'/(family+'-'+profile+'.zp64'))==digest(Path('build/opt-after/round160/native')/(family+'-'+profile+'.zp64'))
calibration=json.loads((w/'calibration/measurements.json').read_text());assert calibration['status']=='green'
for a,b in zip(calibration['rows'][:3],calibration['rows'][3:],strict=True):assert a['workload']==b['workload'] and a['prg_sha256']==b['prg_sha256'] and a['metrics']['cycles']==b['metrics']['cycles']
equivalences=[]
inventory={path for proof in proofs.values() for path in proof['sha256']}
for path in sorted(inventory):
 if not path.endswith('.equivalence.json'):continue
 p=Path(path);e=json.loads(p.read_text());assert e['planner_sha256']==e['before_planner_sha256']==digest(Path(e['planner']))==digest(w/'frame_layout-before.zig')
 assert e['source_sha256']==digest(Path(e['source'])) and e['before_json_sha256']==digest(Path(e['before_json']))==e['after_json_sha256']==digest(p.with_name(p.name.replace('.equivalence.json','.json')))
 assert e['executed_generator_sha256']==digest(Path(e['executed_generator']));equivalences.append(path)
assert equivalences
_,start=load_snapshot(out/'round137-before.jsonl');assert len(start)==321 and start.keys()<=after.keys()
sources=[(w/'word_shift_high_zero-before.zig',Path('src/codegen/tass64/word_shift_high_zero.zig')),(w/'word_shift_high_zero_tests-before.zig',Path('src/word_shift_high_zero_tests.zig'))]
patch=''.join(''.join(difflib.unified_diff(old.read_text().splitlines(keepends=True) if old else [],new.read_text().splitlines(keepends=True),fromfile='a/'+str(new) if old else '/dev/null',tofile='b/'+str(new))) for old,new in sources)
assert len(changes)==7 and sum(v['bytes'] for v in changes.values())==-45 and sum(v['cycles'] for v in changes.values())==-76
paths=[Path(__file__),w/'DESIGN.md',w/'contracts.py',w/'corpus.py',w/'corpus-before.json',w/'corpus-after.json',w/'corpus-contracts.json',w/'corpus-changes.json',w/'unit-final.log',w/'host-final.log',w/'sections-final.log',w/'zp64c-before',w/'zp64c-after',w/'native/compare',w/'native/build-provenance.json',w/'native/final-suite.log',*[w/v for v in proof_paths.values()],*matrix_files,*[p for pair in sources for p in pair if p is not None]]
paths.extend(sorted((w/'native').glob('*.py')));paths.extend(sorted((w/'native').glob('*.cpp')))
paths.extend([w/'controls.py',w/'calibrate.py',w/'trace-benchmark-layout.py',w/'host-cost.py',w/'raw/generate.py',w/'raw/compare.cpp',w/'raw/compare',w/'public/run.py',w/'public/boundaries.py',w/'vice/public-stack.py',Path('examples/benchmarks/calls/public_shift_static.zp64'),Path('examples/benchmarks/calls/public_shift_stack.zp64'),Path('examples/benchmarks/calls/bounded_shift_static.zp64'),Path('examples/benchmarks/calls/bounded_shift_stack.zp64')])
assert not Path('src/.r177_frame_metadata.zig').exists() and not Path('src/codegen/tass64/.r177_frame_layout_before.zig').exists()
report=dict(status='green',common_artifacts=344,changed=changes,total_size_delta=-45,total_cycles_delta=-76,store_contracts=contracts,matrices=matrices,public_examples=public_rows,targeted_paired_calls=6397952,primitive_paired_cases=8388608,fresh_source_peddle_pairs=532480,identical_image_oracle_pairs=identity+public_identity,public_identity_oracle_pairs=public_identity,total_fresh_peddle_pairs=8921088,additional_actual_main_pairs=16,additional_boundary_pairs=16,additional_timing_pairs=15,reclaimed_scalar_cells=0,reclaimed_storage_bytes=0,source_decimal_cases=0,raw_decimal_cases=4194304,module_placement_prgs_equal=103,module_sidecars_equal=818,compiler_before_sha256=digest(w/'zp64c-before'),compiler_after_sha256=digest(w/'zp64c-after'),combined_rounds137_177=dict(common_artifacts=321,size_delta=sum(after[s]['prg_bytes']-v['prg_bytes'] for s,v in start.items()),cycles_delta=sum(after[s].get('cycles',0)-v.get('cycles',0) for s,v in start.items())),planner_equivalence_records=equivalences,method='R177 proves local X=0 and low A<128 from immediate LDA, runtime AND, accumulator LSR and the exact retained widened-mask PHA/TXA/AND0/TAX/PLA bridge. Replace only general high-byte shift arithmetic or previous carry/INX packet with retained ASL/TAY or ASL/PHA/PLA. All flags are exact even when live, with every actual stack access retained. No input specialization, ABI/interface/allocation or language change. Separate bounded-only bridge facts do not consume old general scratch serials. Independent Python reaching bounds and exact-deletion audits certify all changes, including removed optimization-only labels. Both original public sources transfer unchanged evidence; new masked-scale static and stack-parameter bridge examples shrink3B/save6cycles, with full caller/main/typed ownership/hardware-bus proofs. General primitive Y/hardware packets save8/6cycles under exhaustive input words and four status contexts including D. All14 historical profiles unchanged; corpus7/344 saves45B/76cycles with no regressions. Data/ZP/reservations and stack footprints stay unchanged. Unchanged source oracles transfer only under SHA-checked image/symbol/metadata/protocol identity. Equal planner sources justify one actual AST inventory plus explicit equivalence record, not fabricated duplicate execution. No competitor rebuilt.',proofs=proofs,sha256={str(p):digest(p) for p in paths})
outputs={'round177-bounded-shifts.json':json.dumps(report,indent=2)+'\n','round177-implementation.patch':patch,'round177-comparison.md':'# Round 177: bounded low-byte shifts\n\n'+compare(before,after),'round177-store-contracts.json':(w/'corpus-contracts.json').read_text(),'round177-store-contracts.py':(w/'contracts.py').read_text(),'round177-record.py':Path(__file__).read_text()}
for name,rel in proof_paths.items():outputs['round177-'+name.replace('_','-')+'.json']=(w/rel).read_text()
for p in sorted((w/'native').glob('*.py'))+sorted((w/'native').glob('*.cpp')):outputs['round177-native-'+p.name]=p.read_text()
for name,rel in {'benchmark-layout.py':'trace-benchmark-layout.py','vice.py':'vice/public-stack.py','raw.py':'raw/generate.py','raw.cpp':'raw/compare.cpp','public.py':'public/run.py','public-boundaries.py':'public/boundaries.py','corpus.py':'corpus.py'}.items():outputs['round177-'+name]=(w/rel).read_text()
for phase,rows in(('before',before),('after',after)):
 metadata=dict(format='zeropage-optimization-v1',label='round177-bounded-shifts-'+phase,compiler_sha256=digest(w/('zp64c-'+phase)),timing_model=TIMING_MODEL);outputs['round177-'+phase+'.jsonl']=''.join(json.dumps(r,sort_keys=True)+'\n' for r in[metadata,*(rows[s] for s in sorted(rows))])
for name,text in outputs.items():
 if(out/name).exists():assert(out/name).read_text()==text,name
for name,text in outputs.items():
 if not(out/name).exists():
  with(out/name).open('x') as f:f.write(text)
(w/'summary.json').write_text(json.dumps(report,indent=2)+'\n');print(json.dumps({k:v for k,v in report.items() if k not in('proofs','sha256','store_contracts','matrices','public_examples','planner_equivalence_records')},indent=2))
