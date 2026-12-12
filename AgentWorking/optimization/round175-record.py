"""Freeze measured R175 evidence; replay must reproduce every durable output."""
import difflib,json,re,sys
from pathlib import Path
if not __debug__:raise SystemExit('Verification requires assertions')
sys.path.insert(0,'scripts')
from optimization_report import load_snapshot,digest,input_digest,TIMING_MODEL,compare
sys.path.insert(0,'build/opt-after/round175');from contracts import verify
w=Path('build/opt-after/round175');out=Path('AgentWorking/optimization')
before=json.loads((w/'corpus-before.json').read_text());after=json.loads((w/'corpus-after.json').read_text());assert len(before)==len(after)==344 and before.keys()==after.keys()
meta,prior=load_snapshot(out/'round174-after.jsonl');assert before==prior and meta['compiler_sha256']==digest(w/'zp64c-before') and digest(w/'zp64c-after')==digest(Path('zig-out/bin/zp64c'))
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
 shifted=shift_audit(Path(a['artifact']+'.asm').read_text(),Path(b['artifact']+'.asm').read_text());assert [name for name in labels[1] if name not in shifted['new_labels']]==labels[0]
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
 ('primary',Path('build/opt-after/round174/calls/zeropage-measurements.json'),w/'calls/zeropage-measurements.json',Path('build/opt-after/round174/calls/zeropage-builds.json'),w/'calls/zeropage-builds.json'),
 ('default-entry',Path('build/opt-after/round174/controls-measurements.json'),w/'controls-measurements.json',w/'controls-before-builds.json',w/'controls-after-builds.json'),
 ('expression-chain',Path('build/opt-after/round174/expressions-after/expression-measurements.json'),w/'expressions-after/expression-measurements.json',Path('build/opt-after/round174/expressions-after/expression-builds.json'),w/'expressions-after/expression-builds.json')):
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
proof_paths=dict(native='native/proof.json',placements='native/placements-proof.json',words='native/words-proof.json',locals='native/locals-proof.json',contexts='native/contexts-proof.json',overflow='native/overflow-proof.json',actual_main='native/main-contexts-proof.json',assignment_mutations='native/storage-mutations/proof.json',raw='raw/proof.json',y_regression='raw/y-regression/proof.json',public_examples='public/proof.json',public_boundaries='public/boundaries-proof.json',bridge_mutations='native/bridge-mutations/proof.json',shift_mutations='native/audit-mutations/proof.json',benchmark_layout='benchmark-layout-proof.json',vice='vice/results.json',calibration='calibration/proof.json',host_cost='host-cost.json')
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
assert proofs['raw']['paired_cases']==41943040 and proofs['y_regression']['identical_image_pairs']==41943040 and proofs['y_regression']['fresh_peddle_pairs']==0
assert proofs['public_examples']['paired_cases']==532480 and len(proofs['public_examples']['rows'])==8
public_rows=[]
for row in proofs['public_examples']['rows']:
 observed=row['observed'];assert observed['freshly_executed_pairs']==observed['cases'] and observed['gain_range']==[2,3] and observed['dead_frame_byte_differences']==0
 convention=row['convention'];prg=124 if convention=='static' else 319;assert row['prg_bytes']==[prg,prg]
 images=[w/'public'/(convention+'-'+phase+'.prg') for phase in('before','after')]
 maps=[json.loads(Path(str(image)+'.zpmap.json').read_text()) for image in images];assert storage(maps[0])==storage(maps[1])
 contract=verify(*images);assert contract['allocation_proof']['shift']['stack_packet_rewrites']==1 and contract['allocation_proof']['reclaimed_bytes']==0 and contract['removed_stores']==0
 working=sum(s['size'] for s in maps[1]['sections'] if s['kind'] in('static_frame','scratch','data','bss','return_slot'));assert working==(9 if convention=='static' else 12)
 cycles=[v/observed['cases'] for v in observed['cycles']]
 if row['scope']=='public-entry':assert cycles==([52,49.5] if convention=='static' else [299,296.5] if row['prefix']==253 else [293,290.5])
 else:assert observed['peak']==([5,5] if convention=='static' else [9,9])
 public_rows.append(dict(**row,mean_cycles=cycles,cycle_improvement_percent=100*(1-cycles[1]/cycles[0]),resident_working_bytes=[working]*2,software_reserved_bytes=0 if convention=='static' else 256,contract=contract))
assert proofs['shift_mutations']['mutation_cases']==5 and proofs['bridge_mutations']['mutation_cases']==2 and proofs['assignment_mutations']['mutation_cases']==2
assert proofs['actual_main']['paired_cases']==16 and proofs['overflow']['paired_cases']==12 and proofs['public_boundaries']['paired_cases']==4 and proofs['benchmark_layout']['paired_cases']==15 and proofs['calibration']['cases']==626 and proofs['vice']['steps']==2
assert (w/'native/remaining-suite.log').read_text().splitlines()==[name+' passed' for name in('placements','words','locals','contexts','overflow','main-contexts')]
assert '1210/1210 tests passed' in(w/'unit-final.log').read_text() and 'Ran 14 tests' in(w/'unit-final.log').read_text()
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
patch=''.join(''.join(difflib.unified_diff(old.read_text().splitlines(keepends=True),new.read_text().splitlines(keepends=True),fromfile='a/'+str(new),tofile='b/'+str(new))) for old,new in sources)
assert len(changes)==7 and sum(v['bytes'] for v in changes.values())==0 and sum(v['cycles'] for v in changes.values())==-91
paths=[Path(__file__),w/'DESIGN.md',w/'contracts.py',w/'corpus.py',w/'corpus-before.json',w/'corpus-after.json',w/'corpus-contracts.json',w/'corpus-changes.json',w/'unit-final.log',w/'host-final.log',w/'sections-final.log',w/'zp64c-before',w/'zp64c-after',w/'native/compare',w/'native/build.log',w/'native/remaining-suite.log',*[w/v for v in proof_paths.values()],*matrix_files,*[p for pair in sources for p in pair]]
paths.extend(sorted((w/'native').glob('*.py')));paths.extend(sorted((w/'native').glob('*.cpp')))
paths.extend([w/'controls.py',w/'calibrate.py',w/'trace-benchmark-layout.py',w/'host-cost.py',w/'raw/generate.py',w/'raw/compare.cpp',w/'raw/compare',w/'raw/y-regression/check.py',w/'public/run.py',w/'public/boundaries.py',w/'vice/public-stack.py',Path('examples/benchmarks/calls/public_shift_static.zp64'),Path('examples/benchmarks/calls/public_shift_stack.zp64')])
assert not Path('src/.r175_frame_metadata.zig').exists() and not Path('src/codegen/tass64/.r175_frame_layout_before.zig').exists()
report=dict(status='green',common_artifacts=344,changed=changes,total_size_delta=0,total_cycles_delta=-91,store_contracts=contracts,matrices=matrices,public_examples=public_rows,targeted_paired_calls=6397952,primitive_paired_cases=41943040,fresh_source_peddle_pairs=532480,identical_image_oracle_pairs=identity,transferred_y_primitive_pairs=41943040,total_fresh_peddle_pairs=42475520,additional_actual_main_pairs=16,additional_boundary_pairs=16,additional_timing_pairs=15,reclaimed_scalar_cells=0,reclaimed_storage_bytes=0,source_decimal_cases=0,raw_decimal_cases=20971520,module_placement_prgs_equal=103,module_sidecars_equal=818,compiler_before_sha256=digest(w/'zp64c-before'),compiler_after_sha256=digest(w/'zp64c-after'),combined_rounds137_175=dict(common_artifacts=321,size_delta=sum(after[s]['prg_bytes']-v['prg_bytes'] for s,v in start.items()),cycles_delta=sum(after[s].get('cycles',0)-v.get('cycles',0) for s,v in start.items())),planner_equivalence_records=equivalences,method='R175 extends the R174 local zero-X shift proof to ASL/PHA/TXA/ROL/TAX/PLA. Replace only TXA/ROL/TAX with BCC/INX/new label; retain actual PHA/PLA and all six encoded bytes. PLA restores NZ; require only outgoing C dead on every CFG continuation. Separate scratch namespaces preserve all existing Y labels. No input/caller specialization, frame/layout/allocation/ABI/interface or source-subset changes. Independent Python reaching-definition/CFG/exact edit audits certify every change. Fresh source public tests compare all hardware bytes and ordered stack bus operations physically; source stack-to-static saved-FP ownership uses exact canonical push/pop packets, independently typed AST policy and actual JSR PCs. No generic arena or hardware mask is added. Exact-fit and overflow probes also physically compare all64KiB except three proved changed opcode bytes. Core historical native domains transfer only under exact image/symbol/source-plan/protocol identity and immutable R174 SHA evidence; their inherited method string mentions older planners, but this round actual planner sources are byte-equal and explicit inventory equivalence records document one AST generator execution. The Y primitive path is freshly generated/assembled but its unchanged Peddle oracles are separately transferred. Original fourteen benchmarks unchanged; two real public calling-convention examples are supplementary, with kernel and whole-main timing scopes explicit. Public stack example is a supported private stack bridge to an exported static kernel, not a direct stack shift or exported stack function.',proofs=proofs,sha256={str(p):digest(p) for p in paths})
outputs={'round175-stack-preserving-shifts.json':json.dumps(report,indent=2)+'\n','round175-implementation.patch':patch,'round175-comparison.md':'# Round 175: stack-preserving known-zero-high shifts\n\n'+compare(before,after),'round175-store-contracts.json':(w/'corpus-contracts.json').read_text(),'round175-store-contracts.py':(w/'contracts.py').read_text(),'round175-record.py':Path(__file__).read_text()}
for name,rel in proof_paths.items():outputs['round175-'+name.replace('_','-')+'.json']=(w/rel).read_text()
for p in sorted((w/'native').glob('*.py'))+sorted((w/'native').glob('*.cpp')):outputs['round175-native-'+p.name]=p.read_text()
for name,rel in {'benchmark-layout.py':'trace-benchmark-layout.py','vice.py':'vice/public-stack.py','raw.py':'raw/generate.py','raw.cpp':'raw/compare.cpp','y-regression.py':'raw/y-regression/check.py','public.py':'public/run.py','public-boundaries.py':'public/boundaries.py','corpus.py':'corpus.py'}.items():outputs['round175-'+name]=(w/rel).read_text()
for phase,rows in(('before',before),('after',after)):
 metadata=dict(format='zeropage-optimization-v1',label='round175-stack-preserving-shifts-'+phase,compiler_sha256=digest(w/('zp64c-'+phase)),timing_model=TIMING_MODEL);outputs['round175-'+phase+'.jsonl']=''.join(json.dumps(r,sort_keys=True)+'\n' for r in[metadata,*(rows[s] for s in sorted(rows))])
for name,text in outputs.items():
 if(out/name).exists():assert(out/name).read_text()==text,name
for name,text in outputs.items():
 if not(out/name).exists():
  with(out/name).open('x') as f:f.write(text)
(w/'summary.json').write_text(json.dumps(report,indent=2)+'\n');print(json.dumps({k:v for k,v in report.items() if k not in('proofs','sha256','store_contracts','matrices','public_examples','planner_equivalence_records')},indent=2))
