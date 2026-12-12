"""Freeze measured R173 evidence; replay must reproduce every durable output."""
import difflib,json,re,sys
from pathlib import Path
if not __debug__:raise SystemExit('Verification requires assertions')
sys.path.insert(0,'scripts')
from optimization_report import load_snapshot,digest,input_digest,TIMING_MODEL,compare
sys.path.insert(0,'build/opt-after/round173');from contracts import verify
w=Path('build/opt-after/round173');out=Path('AgentWorking/optimization')
before=json.loads((w/'corpus-before.json').read_text());after=json.loads((w/'corpus-after.json').read_text());assert len(before)==len(after)==344 and before.keys()==after.keys()
meta,prior=load_snapshot(out/'round172-after.jsonl');assert before==prior and meta['compiler_sha256']==digest(w/'zp64c-before') and digest(w/'zp64c-after')==digest(Path('zig-out/bin/zp64c'))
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
 labels=[re.findall(r'^(\w+):$',Path(r['artifact']+'.asm').read_text(),re.M) for r in(a,b)];from allocation import records as allocation_records
 removed=allocation_records(Path(b['artifact']+'.asm').read_text());assert labels[1]==[name for name in labels[0] if name not in removed]
 assert a.get('software_stack_capacity')==b.get('software_stack_capacity')
 if 'static_frame_bytes' in a:assert a['static_frame_bytes']-b['static_frame_bytes']==contracts[source]['allocation_proof']['reclaimed_bytes']
 for key in('software_stack_written','hardware_stack_peak'):
  if key in a:assert b[key]<=a[key]
 delta=dict(bytes=b['prg_bytes']-a['prg_bytes'],cycles=b.get('cycles',0)-a.get('cycles',0));assert all(v<=0 for v in delta.values()),(source,delta)
 if a['prg_sha256']!=b['prg_sha256'] or any(delta.values()):changes[source]=delta
assert changes==json.loads((w/'corpus-changes.json').read_text())
assert sum(c['allocation_proof']['reclaimed_cells'] for c in contracts.values())==75 and sum(c['allocation_proof']['reclaimed_bytes'] for c in contracts.values())==98
assert all(c['removed_stores']==0 for c in contracts.values())
control_sources=json.loads((out/'round38-corpus-invariants.json').read_text())['saved_control_sources'];assert len(control_sources)==103 and all(before[s]['prg_sha256']==after[s]['prg_sha256'] for s in control_sources)
sidecars=[];base=Path('build/opt-after/round137/after-cwd/build/emu')
for p in sorted(base.rglob('*')):
 if p.is_file() and('.zpmod' in p.name or p.suffix.lower()=='.d64'):
  assert p.read_bytes()==(Path('build/emu')/p.relative_to(base)).read_bytes();sidecars.append(str(p.relative_to(base)))
assert len(sidecars)==818
matrices=[];matrix_files=[]
for profile,left,right,leftbuild,rightbuild in(
 ('primary',Path('build/opt-after/round172/calls/zeropage-measurements.json'),w/'calls/zeropage-measurements.json',Path('build/opt-after/round172/calls/zeropage-builds.json'),w/'calls/zeropage-builds.json'),
 ('default-entry',Path('build/opt-after/round172/controls-measurements.json'),w/'controls-measurements.json',w/'controls-before-builds.json',w/'controls-after-builds.json'),
 ('expression-chain',Path('build/opt-after/round172/expressions-after/expression-measurements.json'),w/'expressions-after/expression-measurements.json',Path('build/opt-after/round172/expressions-after/expression-builds.json'),w/'expressions-after/expression-builds.json')):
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
proof_paths=dict(native='native/proof.json',placements='native/placements-proof.json',words='native/words-proof.json',locals='native/locals-proof.json',contexts='native/contexts-proof.json',overflow='native/overflow-proof.json',actual_main='native/main-contexts-proof.json',assignment_mutations='native/storage-mutations/proof.json',page_layout='page-layout-proof.json',benchmark_layout='benchmark-layout-proof.json',vice='vice/results.json',calibration='calibration/proof.json',host_cost='host-cost.json')
proofs={k:json.loads((w/v).read_text()) for k,v in proof_paths.items()}
for name,p in proofs.items():
 if name!='host_cost':assert p['status']=='green'
 for filename,sha in p['sha256'].items():assert digest(Path(filename))==sha,(name,filename)
for name,count in dict(native=974848,placements=417792,words=4128768,locals=458752,contexts=417792).items():assert proofs[name]['paired_calls']==count
assert proofs['page_layout']['paired_cases']==1 and proofs['page_layout']['category_deltas']['branch_page']==-1
for family in('native','placements','words','locals','contexts'):
 for row in proofs[family]['rows']:assert row['observed']['cycles'][0]==row['observed']['cycles'][1] and row['observed']['dead_frame_byte_differences']==0
assert proofs['assignment_mutations']['mutation_cases']==5 and proofs['actual_main']['paired_cases']==16 and proofs['overflow']['paired_cases']==12 and proofs['benchmark_layout']['paired_cases']==15 and proofs['calibration']['cases']==626 and proofs['vice']['steps']==2
assert (w/'native/remaining-suite.log').read_text().splitlines()==[name+' passed' for name in('placements','words','locals','contexts','overflow','main-contexts')]
assert '1193/1193 tests passed' in(w/'unit-final.log').read_text() and 'Ran 14 tests' in(w/'unit-final.log').read_text()
assert (w/'host-final.log').read_text().splitlines()[-1]=='host-emulated 229 language pass, 571 language compile-fail, 9 language runtime-fail, 109 smoke cases'
assert '74 fixtures' in(w/'sections-final.log').read_text()
for family in('words','locals'):
 for profile in('known','relative'):assert digest(w/'native'/(family+'-'+profile+'.zp64'))==digest(Path('build/opt-after/round160/native')/(family+'-'+profile+'.zp64'))
calibration=json.loads((w/'calibration/measurements.json').read_text());assert calibration['status']=='green'
for a,b in zip(calibration['rows'][:3],calibration['rows'][3:],strict=True):assert a['workload']==b['workload'] and a['prg_sha256']==b['prg_sha256'] and a['metrics']['cycles']==b['metrics']['cycles']
_,start=load_snapshot(out/'round137-before.jsonl');assert len(start)==321 and start.keys()<=after.keys()
sources=[(w/'private_local_stores-before.zig',Path('src/codegen/tass64/private_local_stores.zig')),(w/'boolean_materialization_backend_tests-before.zig',Path('src/codegen/tass64/boolean_materialization_backend_tests.zig')),(w/'pipeline-before.zig',Path('src/codegen/tass64/pipeline.zig')),(w/'root-before.zig',Path('src/root.zig')),(None,Path('src/private_local_storage_tests.zig'))]
patch=''.join(''.join(difflib.unified_diff(old.read_text().splitlines(keepends=True) if old else [],new.read_text().splitlines(keepends=True),fromfile='a/'+str(new) if old else '/dev/null',tofile='b/'+str(new))) for old,new in sources)
paths=[Path(__file__),w/'DESIGN.md',w/'contracts.py',w/'corpus.py',w/'corpus-before.json',w/'corpus-after.json',w/'corpus-contracts.json',w/'corpus-changes.json',w/'unit-final.log',w/'host-final.log',w/'sections-final.log',w/'zp64c-before',w/'zp64c-after',w/'native/compare',w/'native/build.log',w/'native/remaining-suite.log',*[w/v for v in proof_paths.values()],*matrix_files,*[new for old,new in sources]]
prior_arithmetic=Path('AgentWorking/optimization/round172-primitives.json');arithmetic=json.loads(prior_arithmetic.read_text());assert arithmetic['sha256']['src/codegen/tass64/word_add_packets.zig']==digest(Path('src/codegen/tass64/word_add_packets.zig'));paths.extend((prior_arithmetic,Path('src/codegen/tass64/word_add_packets.zig')))
paths.extend(sorted((w/'native').glob('*.py')));paths.extend(sorted((w/'native').glob('*.cpp')));paths.extend([w/'controls.py',w/'calibrate.py',w/'trace-benchmark-layout.py',w/'host-cost.py',w/'page-layout.py',w/'vice/static.py'])
assert not Path('src/.r173_frame_metadata.zig').exists() and not Path('src/codegen/tass64/.r173_frame_layout_before.zig').exists()
report=dict(status='green',common_artifacts=344,changed=changes,total_size_delta=sum(v['bytes'] for v in changes.values()),total_cycles_delta=sum(v['cycles'] for v in changes.values()),store_contracts=contracts,matrices=matrices,targeted_paired_calls=6397952,primitive_paired_cases=0,assignment_edge_pairs=0,total_peddle_pairs=6397952,additional_actual_main_pairs=16,additional_boundary_pairs=12,additional_timing_pairs=15,additional_page_layout_pairs=1,reclaimed_scalar_cells=75,reclaimed_storage_bytes=98,decimal_cases=0,module_placement_prgs_equal=103,module_sidecars_equal=818,compiler_before_sha256=digest(w/'zp64c-before'),compiler_after_sha256=digest(w/'zp64c-after'),combined_rounds137_173=dict(common_artifacts=321,size_delta=sum(after[s]['prg_bytes']-v['prg_bytes'] for s,v in start.items()),cycles_delta=sum(after[s].get('cycles',0)-v.get('cycles',0) for s,v in start.items())),method='Reclaim only exact canonical, uniquely owned scalar declarations after the full typed unread-private-local store proof. Existing computations and source assignment records remain; no symbol claims an address for an elided object. Independently validate source inventory, old object extent, exact removed declarations, surviving data geometry and every retained instruction. Logical source cells are distinct from physical allocations in native checks; old reserved bytes remain write/read-free canaries and all retained physical bytes compare through proved relocation spans. Both conventions and all fourteen original profiles, private/public caller domains, original main and overflow cases remain. Target cycles are unchanged in benchmarks; the sole corpus one-cycle gain is independently attributed to branch-page placement. Module/public/observer fallbacks remain unchanged. No arithmetic implementation changes or primitive replays are claimed this round',proofs=proofs,sha256={str(p):digest(p) for p in paths})
outputs={'round173-private-static-storage.json':json.dumps(report,indent=2)+'\n','round173-implementation.patch':patch,'round173-comparison.md':'# Round 173: unread private static storage\n\n'+compare(before,after),'round173-store-contracts.json':(w/'corpus-contracts.json').read_text(),'round173-store-contracts.py':(w/'contracts.py').read_text(),'round173-record.py':Path(__file__).read_text()}
for name,rel in proof_paths.items():outputs['round173-'+name.replace('_','-')+'.json']=(w/rel).read_text()
for p in sorted((w/'native').glob('*.py'))+sorted((w/'native').glob('*.cpp')):outputs['round173-native-'+p.name]=p.read_text()
for name,rel in {'benchmark-layout.py':'trace-benchmark-layout.py','vice.py':'vice/static.py','page-layout.py':'page-layout.py','corpus.py':'corpus.py'}.items():outputs['round173-'+name]=(w/rel).read_text()
for phase,rows in(('before',before),('after',after)):
 metadata=dict(format='zeropage-optimization-v1',label='round173-private-static-storage-'+phase,compiler_sha256=digest(w/('zp64c-'+phase)),timing_model=TIMING_MODEL);outputs['round173-'+phase+'.jsonl']=''.join(json.dumps(r,sort_keys=True)+'\n' for r in[metadata,*(rows[s] for s in sorted(rows))])
for name,text in outputs.items():
 if(out/name).exists():assert(out/name).read_text()==text,name
for name,text in outputs.items():
 if not(out/name).exists():
  with(out/name).open('x') as f:f.write(text)
(w/'summary.json').write_text(json.dumps(report,indent=2)+'\n');print(json.dumps({k:v for k,v in report.items() if k not in('proofs','sha256','store_contracts','matrices')},indent=2))
