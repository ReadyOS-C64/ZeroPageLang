"""Freeze R183 only after replaying measured contracts and all evidence hashes."""
import difflib,json,re,sys
from pathlib import Path
if not __debug__:raise SystemExit('Verification requires assertions')
sys.path.insert(0,'scripts')
from optimization_report import digest,input_digest,load_snapshot,TIMING_MODEL,compare
sys.path.insert(0,'build/opt-after/round183')
from contracts import verify
from native.parameter_proof import records as parameter_records
w=Path('build/opt-after/round183');out=Path('AgentWorking/optimization')
before=json.loads((w/'corpus-before.json').read_text());after=json.loads((w/'corpus-after.json').read_text())
meta,prior=load_snapshot(out/'round182-after.jsonl');assert before==prior and len(after)==344 and before.keys()==after.keys()
assert digest(w/'zp64c-after')=='12cb19d0e68e81bb1b236a34847d123ac09f3d10c1d4caa8e06ad626eb1529e3'
assert meta['compiler_sha256']==digest(w/'zp64c-before') and digest(w/'zp64c-after')==digest(Path('zig-out/bin/zp64c'))
contracts=json.loads((w/'corpus-contracts.json').read_text());changes={};files=[]
def low_symbols(p):return {m[2]:int(m[1],16)for line in Path(str(p)+'.labels').read_text().splitlines()if(m:=re.fullmatch(r'al ([0-9a-fA-F]+) \.(.+)',line))and int(m[1],16)<256}
for source,a in before.items():
 b=after[source];assert a['input_sha256']==b['input_sha256']==input_digest(Path(source)) and a['source_sha256']==b['source_sha256']==digest(Path(source))
 assert a.get('intercepted_calls')==b.get('intercepted_calls')
 for row in(a,b):assert digest(Path(row['artifact']))==row['prg_sha256']
 images=[Path(r['artifact'])for r in(a,b)];maps=[json.loads(Path(str(p)+'.zpmap.json').read_text())for p in images]
 assert maps[0].get('zero_page')==maps[1].get('zero_page') and low_symbols(images[0])==low_symbols(images[1])
 c=verify(*images,source=Path(source));assert c==contracts[source]
 labels=[re.findall(r'^(\w+):$',Path(str(p)+'.asm').read_text(),re.M)for p in images]
 removed=set(parameter_records(Path(str(images[1])+'.asm').read_text()))
 assert labels[1]==[label for label in labels[0]if label not in removed]
 assert a.get('software_stack_capacity')==b.get('software_stack_capacity')
 if 'static_frame_bytes'in a:assert a['static_frame_bytes']-b['static_frame_bytes']==c['allocation_proof']['reclaimed_bytes']
 for k in('software_stack_written','hardware_stack_peak'):
  if k in a:assert b[k]<=a[k]
 d=dict(bytes=b['prg_bytes']-a['prg_bytes'],cycles=b.get('cycles',0)-a.get('cycles',0));assert all(v<=0 for v in d.values()),(source,d)
 if a['prg_sha256']!=b['prg_sha256']or any(d.values()):changes[source]=d
assert changes==json.loads((w/'corpus-changes.json').read_text())
assert sum(c['allocation_proof']['reclaimed_cells']for c in contracts.values())==0
assert sum(c['allocation_proof']['reclaimed_bytes']for c in contracts.values())==0
assert sum(c['removed_stores']for c in contracts.values())==0
assert len(changes)==1 and sum(c['entry_certificate']['removed_loads']for c in contracts.values())==1
assert sum(c['entry_certificate']['edges']for c in contracts.values())==6
assert sum(d['bytes']for d in changes.values())==-2 and sum(d['cycles']for d in changes.values())==-295
controls=json.loads((out/'round38-corpus-invariants.json').read_text())['saved_control_sources'];assert len(controls)==103 and all(before[s]['prg_sha256']==after[s]['prg_sha256']for s in controls)
sidecars=[];base=Path('build/opt-after/round137/after-cwd/build/emu')
for p in sorted(base.rglob('*')):
 if p.is_file()and('.zpmod'in p.name or p.suffix.lower()=='.d64'):
  assert p.read_bytes()==(Path('build/emu')/p.relative_to(base)).read_bytes();sidecars.append(str(p.relative_to(base)))
assert len(sidecars)==818
matrices=[];archived_sources=[]
for profile,lm,rm,lb,rb in(
 ('primary',Path('build/opt-after/round182/calls/zeropage-measurements.json'),w/'calls/zeropage-measurements.json',Path('build/opt-after/round182/calls/zeropage-builds.json'),w/'calls/zeropage-builds.json'),
 ('default-entry',Path('build/opt-after/round182/controls-measurements.json'),w/'controls-measurements.json',w/'controls-before-builds.json',w/'controls-after-builds.json'),
 ('expression-chain',Path('build/opt-after/round182/expressions-after/expression-measurements.json'),w/'expressions-after/expression-measurements.json',Path('build/opt-after/round182/expressions-after/expression-builds.json'),w/'expressions-after/expression-builds.json')):
 metrics=[json.loads(p.read_text())for p in(lm,rm)];builds=[json.loads(p.read_text())for p in(lb,rb)];files.extend((lm,rm,lb,rb));rows=[]
 assert all(m['status']=='green'for m in metrics) and metrics[0]['runner_sha256']==metrics[1]['runner_sha256']==digest(Path('build/opt-after/round151/calibration-peddle-built.dylib'))
 assert metrics[1]['manifest_sha256']==digest(rb)
 for a,b,x,y in zip(metrics[0]['rows'],metrics[1]['rows'],*builds,strict=True):
  assert(a['compiler'],a['workload'],a['cases'])==(b['compiler'],b['workload'],b['cases']) and x['source_sha256']==y['source_sha256']
  for m,build,phase in((a,x,'before'),(b,y,'after')):
   assert build['compiler_sha256']==digest(w/('zp64c-'+phase)) and m['prg_sha256']==build['files']['workload.prg']==digest(Path(build['artifact'])) and digest(Path(build['source']))==build['source_sha256']
  c=verify(x['artifact'],y['artifact'],source=Path(x['source']))
  for key in('software_stack','total_distinct_zp_bytes'):assert a['footprint'][key]==b['footprint'][key]
  timed=lambda m:{v for first,end in m['footprint']['timed_zp_bytes']for v in range(first,end)}
  left,right=timed(a),timed(b);assert right<=left
  target=profile in('primary','default-entry')and a['compiler'].endswith('stack')and a['workload']=='branch'
  expected_removed={a['footprint']['software_stack']['zp_fp']+i for i in(0,1)}if target else set()
  assert left-right==expected_removed
  assert a['footprint']['linker']['resident_working_bytes']-b['footprint']['linker']['resident_working_bytes']==c['allocation_proof']['reclaimed_bytes']
  assert a['metrics']['peak_hardware_stack_additional_bytes']==b['metrics']['peak_hardware_stack_additional_bytes']
  assert b['footprint']['software_stack_written_high_water']<=a['footprint']['software_stack_written_high_water']
  changed=x['files']['workload.prg']!=y['files']['workload.prg']
  assert changed==(profile in('primary','default-entry')and a['compiler'].endswith('stack')and a['workload']=='branch')
  assert c['removed_stores']==0 and c['allocation_proof']['reclaimed_bytes']==0
  if changed:assert c['entry_certificate']['removed_loads']==1 and c['entry_certificate']['replaced_loads']==0
  from call_calibration_protocol import cases
  expected={v.name:v for v in cases(a['workload'])}
  for l,r in zip(a['cases_detail'],b['cases_detail'],strict=True):
   v=expected[l['name']];gain=5*sum(((v.inputs[2]+9*i)&255)>=64 for i in range(v.count))if changed else 0
   assert l['name']==r['name']and l['cycles']-r['cycles']==gain
  rows.append(dict(compiler=a['compiler'],workload=a['workload'],cases=a['cases'],prg_bytes=[m['footprint']['prg_bytes']for m in(a,b)],cycles=[m['metrics']['cycles']for m in(a,b)],hardware_peak=[m['metrics']['peak_hardware_stack_additional_bytes']for m in(a,b)],working_ram=[m['footprint']['linker']['resident_working_bytes']for m in(a,b)],software_written=[m['footprint']['software_stack_written_high_water']for m in(a,b)],software_reservation=[m['footprint']['software_stack']for m in(a,b)],timed_zp=[m['footprint']['timed_zp_bytes']for m in(a,b)],store_contract=c))
  archived_sources.append((profile+'-'+y['compiler']+'-'+y['workload'],Path(y['source']),y['source_sha256']))
 matrices.append(dict(profile=profile,rows=rows))
proof_paths=dict(native='native/proof.json',placements='native/placements-proof.json',words='native/words-proof.json',locals='native/locals-proof.json',contexts='native/contexts-proof.json',overflow='native/overflow-proof.json',actual_main='native/main-contexts-proof.json',stack_mutations='native/stack-mutations/proof.json',protocol_mutations='native/protocol-mutations/proof.json',strong_private='native/strong-private/proof.json',hardware_mutations='native/hardware-mutations/proof.json',public_examples='public/proof.json',hotspots='hot/proof.json',benchmark_layout='benchmark-layout-proof.json',vice='vice/results.json',calibration='calibration/proof.json',host_cost='host-cost.json',load_bytes='load-bytes.json',corpus_layout='corpus-layout.json')
proofs={k:json.loads((w/v).read_text())for k,v in proof_paths.items()}
for name,p in proofs.items():
 if name!='host_cost':assert p['status']=='green'
 for filename,sha in p['sha256'].items():assert digest(Path(filename))==sha,(name,filename)
assert proofs['load_bytes']['corpus_saved_bytes']==2 and proofs['load_bytes']['benchmark_saved_bytes']==4 and proofs['load_bytes']['reads']==3
assert proofs['corpus_layout']['paired_cases']==1 and proofs['corpus_layout']['executed_deleted_read_cycles']==295 and proofs['corpus_layout']['branch_page_cycle_delta']==proofs['corpus_layout']['indexed_page_cycle_delta']==0
legacy=('native','placements','words','locals','contexts');fresh=sum(r['observed']['freshly_executed_pairs']for k in legacy for r in proofs[k]['rows']);identity=sum(r['observed']['identity_proved_pairs']for k in legacy for r in proofs[k]['rows'])
assert(fresh,identity)==(139264,6258688)
assert proofs['strong_private']['paired_cases']==fresh and len(proofs['strong_private']['rows'])==2
public=proofs['public_examples'];assert public['paired_cases']==1597440 and len(public['rows'])==24
assert sum(r['observed']['freshly_executed_pairs']for r in public['rows'])==0
assert sum(r['observed']['identity_proved_pairs']for r in public['rows'])==1597440
for r in public['rows']:assert r['prg_bytes'][0]==r['prg_bytes'][1]and r['observed']['gain_range']==[0,0]
for profile in('public','bounded','word_bounded'):
 for abi in('static','stack'):
  s=Path('examples/benchmarks/calls')/(profile+'_shift_'+abi+'.zp64');archived_sources.append((profile+'-'+abi,s,digest(s)))
assert proofs['stack_mutations']['mutation_cases']==48 and proofs['protocol_mutations']['mutation_cases']==6
assert proofs['hardware_mutations']['mutation_cases']==1 and proofs['hardware_mutations']['hardware_protocol_checks']==8
assert proofs['actual_main']['paired_cases']==16 and proofs['overflow']['paired_cases']==12 and proofs['hotspots']['profiled_cases']==12 and proofs['benchmark_layout']['paired_cases']==24 and proofs['calibration']['cases']==626 and proofs['vice']['steps']==2
assert(w/'native/final-suite.log').read_text().splitlines()==[k+' passed'for k in('run','placements','words','locals','contexts','overflow','main-contexts')]
assert'1284/1284 tests passed'in(w/'unit-final.log').read_text()and'Ran 14 tests'in(w/'unit-final.log').read_text()
assert(w/'host-final.log').read_text().splitlines()[-1]=='host-emulated 229 language pass, 571 language compile-fail, 9 language runtime-fail, 109 smoke cases'
assert'74 fixtures'in(w/'sections-final.log').read_text()
cal=json.loads((w/'calibration/measurements.json').read_text())
for a,b in zip(cal['rows'][:3],cal['rows'][3:],strict=True):assert a['workload']==b['workload']and a['prg_sha256']==b['prg_sha256']and a['metrics']['cycles']==b['metrics']['cycles']
assert len(archived_sources)==20;source_rows=[];outputs={}
for name,s,sha in archived_sources:
 assert digest(s)==sha;target=out/('round183-source-'+name+'.zp64');outputs[target.name]=s.read_text();source_rows.append(dict(name=name,source=str(s),source_sha256=sha,archived_source=str(target)));files.append(s)
sources=[(w/(name+'-before.zig'),Path('src/codegen/tass64')/(name+'.zig'))for name in('pipeline','word_zero_compare_backend_tests','private_entry_loads')]+[(None,Path('src/codegen/tass64')/(name+'.zig'))for name in('cfg_predecessors','stack_available_loads')]
patch=''.join(''.join(difflib.unified_diff(old.read_text().splitlines(keepends=True)if old else[],new.read_text().splitlines(keepends=True),fromfile='a/'+str(new)if old else'/dev/null',tofile='b/'+str(new)))for old,new in sources)
_,start=load_snapshot(out/'round137-before.jsonl');assert len(start)==321 and start.keys()<=after.keys()
files.extend([Path(__file__),w/'contracts.py',w/'corpus.py',w/'corpus-before.json',w/'corpus-after.json',w/'corpus-contracts.json',w/'corpus-changes.json',w/'unit-final.log',w/'host-final.log',w/'sections-final.log',w/'zp64c-before',w/'zp64c-after',w/'native/final-suite.log',w/'native/build-provenance.json',w/'native/build-public-provenance.json',w/'controls.py',w/'calibrate.py',w/'host-cost.py',w/'profile-primary.py',w/'trace-benchmark-layout.py',w/'load-bytes.py',w/'corpus-layout.py',w/'public/run.py',w/'vice/private-entry.py',*[w/v for v in proof_paths.values()],*[p for pair in sources for p in pair if p]])
files.extend(sorted((w/'native').glob('*.py')));files.extend(sorted((w/'native').glob('*.cpp')))
assert not Path('src/.r179_frame_metadata.zig').exists()and not Path('src/codegen/tass64/.r179_frame_layout_before.zig').exists()and not list(Path('src').glob('.r179_parameters_*.zig'))
report=dict(status='green',common_artifacts=344,changed=changes,total_size_delta=sum(d['bytes']for d in changes.values()),total_cycles_delta=sum(d['cycles']for d in changes.values()),store_contracts=contracts,matrices=matrices,public_examples=public['rows'],targeted_paired_calls=fresh+identity,fresh_source_peddle_pairs=fresh,additional_strong_hardware_replays=fresh,total_fresh_domain_pair_executions=2*fresh,identical_image_oracle_pairs=identity+1597440,public_identity_oracle_pairs=1597440,additional_actual_main_pairs=16,additional_boundary_pairs=12,additional_timing_pairs=24,profiled_primary_cases=12,reclaimed_scalar_objects=0,reclaimed_storage_bytes=0,private_stack_reads=sum(c['entry_certificate']['removed_loads']for c in contracts.values()),local_value_predecessor_edges=sum(c['entry_certificate']['edges']for c in contracts.values()),module_placement_prgs_equal=103,module_sidecars_equal=818,source_decimal_cases=0,compiler_before_sha256=digest(w/'zp64c-before'),compiler_after_sha256=digest(w/'zp64c-after'),combined_rounds137_183=dict(common_artifacts=321,size_delta=sum(after[s]['prg_bytes']-v['prg_bytes']for s,v in start.items()),cycles_delta=sum(after[s].get('cycles',0)-v.get('cycles',0)for s,v in start.items())),source_archive=source_rows,method='R183 omits only redundant (FP/SP),Y LDA reads within a source-private C000-D000 arena. Production pointer certificates prove actual addresses; backward complete predecessors prove a real same-byte load on every path and no A/alias clobber. Independent Python main/callee literal-byte interpretation resolves actual assembler equates from unknown entry, without using production pointer certificates; separate forward local value meets start at real loads. Simultaneous NZ demand checks guard all deletions while every Y setup, register value, store, allocation, source label/protocol, raw call and actual stack event remains. Public/module/placement and image/stack observers remain guarded. Both original stack branch profiles save2B and45105cy, exactly5cy for9021 second comparisons; twelve other original profiles and six public sources stay identical. Working RAM, reservations, peaks and total distinct ZP agree; timed branch kernels stop touching the FP pair (6 to4 bytes). Corpus1/344 saves2B/295cy. Independent opcode widths and instruction stepping expose all bytes/cycles with no page contribution in these cases. Shared literal predecessor graph also captures unsectioned incoming controls; old private caller stages remain otherwise identical. Unique source pairs and stronger reruns are separate from unchanged complete-protocol oracle transfers. No competitor rebuilt or ranking claimed',proofs=proofs,sha256={str(p):digest(p)for p in files})
outputs.update({'round183-stack-available-loads.json':json.dumps(report,indent=2)+'\n','round183-implementation.patch':patch,'round183-comparison.md':'# Round 180: redundant private stack reads\n\n'+compare(before,after),'round183-store-contracts.json':(w/'corpus-contracts.json').read_text(),'round183-store-contracts.py':(w/'contracts.py').read_text(),'round183-record.py':Path(__file__).read_text(),'round183-source-content.json':json.dumps(dict(status='green',sources=20,rows=source_rows),indent=2)+'\n'})
for name,rel in proof_paths.items():outputs['round183-'+name.replace('_','-')+'.json']=(w/rel).read_text()
for p in sorted((w/'native').glob('*.py'))+sorted((w/'native').glob('*.cpp')):outputs['round183-native-'+p.name]=p.read_text()
for name,rel in {'benchmark-layout.py':'trace-benchmark-layout.py','vice.py':'vice/private-entry.py','public.py':'public/run.py','corpus.py':'corpus.py','primary-hotspots.py':'profile-primary.py','calibrate.py':'calibrate.py','host-cost.py':'host-cost.py','load-bytes.py':'load-bytes.py','corpus-layout.py':'corpus-layout.py'}.items():outputs['round183-'+name]=(w/rel).read_text()
for phase,rows in(('before',before),('after',after)):
 metadata=dict(format='zeropage-optimization-v1',label='round183-stack-available-loads-'+phase,compiler_sha256=digest(w/('zp64c-'+phase)),timing_model=TIMING_MODEL);outputs['round183-'+phase+'.jsonl']=''.join(json.dumps(r,sort_keys=True)+'\n'for r in[metadata,*(rows[s]for s in sorted(rows))])
for name,text in outputs.items():
 if(out/name).exists():assert(out/name).read_text()==text,name
for name,text in outputs.items():
 if not(out/name).exists():
  with(out/name).open('x')as f:f.write(text)
(w/'summary.json').write_text(json.dumps(report,indent=2)+'\n')
print(json.dumps({k:v for k,v in report.items()if k not in('proofs','sha256','store_contracts','matrices','public_examples','source_archive')},indent=2))
