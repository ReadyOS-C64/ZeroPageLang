"""Freeze a current pinned comparison and a separately labelled inlining probe."""
import json,re,sys
from pathlib import Path
sys.path.insert(0,'scripts');from optimization_report import digest,input_digest
w=Path('build/opt-after/round199');root=w/'comparison';out=Path('AgentWorking/optimization');builds=json.loads((root/'all-builds.json').read_text());metrics=json.loads((root/'all-measurements.json').read_text());pins_path=Path('../sidetris-compiler-comparison/TOOLCHAINS.json');pins=json.loads(pins_path.read_text());prior_path=out/'round198-dead-cpu-results.json';prior=json.loads(prior_path.read_text());compiler=digest(root/'zp64c-frozen');assert compiler==prior['compiler_final_sha256']==digest('zig-out/bin/zp64c')=='169e24fcffd8726e887f3c169617ea3dacbe530a27eb6510d98faa2e1e2fc32e'
assert metrics['status']=='green'and len(builds)==len(metrics['rows'])==18 and sum(r['cases']for r in metrics['rows'])==4242
assert metrics['manifest_sha256']==digest(root/'all-builds.json')and metrics['runner_sha256']==digest('build/opt-after/round151/calibration-peddle-built.dylib')
files=[Path(__file__),pins_path,prior_path,root/'zp64c-frozen',Path('build/opt-after/round151/calibration-peddle-built.dylib')];source_rows=[];seen=set();table=[];expected={}
for a,b in zip(builds,metrics['rows'],strict=True):
 assert (a['compiler'],a['workload'])==(b['compiler'],b['workload'])and a['files']['workload.prg']==b['prg_sha256']==digest(a['artifact'])and a['source_sha256']==digest(a['source'])
 if a['compiler'].startswith('zeropage'):
  assert a['compiler_sha256']==compiler
  group=json.loads(Path('build/opt-after/round198/calls/zeropage-builds.json').read_text());old=next(r for r in group if(r['compiler'],r['workload'])==(a['compiler'],a['workload']))
  for suffix in('','.asm','.labels'):assert Path(old['artifact']+suffix).read_bytes()==Path(a['artifact']+suffix).read_bytes()
 elif a['compiler'].startswith('oscar64'):assert a['compiler_sha256']==pins['oscar64']['sha256']
 else:assert a['compiler_sha256']==pins['prog8']['sha256']
 source=Path(a['source']);resolved=source.resolve()
 if resolved not in seen:
  seen.add(resolved);archive=out/('round199-source-'+str(source.relative_to(Path.cwd())if source.is_absolute()else source).replace('/','-'));text=source.read_text()
  if archive.exists():assert archive.read_text()==text
  else:archive.write_text(text)
  source_rows.append(dict(source=str(source),archive=str(archive),sha256=digest(source),input_sha256=input_digest(source)if source.suffix=='.zp64'else None));files.append(source)
 f=b['footprint'];table.append(dict(profile=a['compiler'],workload=a['workload'],prg_bytes=f['prg_bytes'],cycles=b['metrics']['cycles'],cases=b['cases'],timed_zp_bytes=sum(end-start for start,end in f['timed_zp_bytes']),lifecycle_zp_bytes=f['total_distinct_zp_bytes'],lifecycle_hardware_peak=b['metrics']['peak_hardware_stack_additional_bytes'],software_written_high_water=f['software_stack_written_high_water'],software_reservation=f['software_stack'],linker=f['linker']))
 expected[(a['compiler'],a['workload'])]=b
assert len(source_rows)==15
for workload in('branch','leaf','nested'):
 a,b=[next(r for r in builds if r['compiler']==p and r['workload']==workload)for p in('oscar64-size','oscar64-speed')];assert Path(a['artifact']).read_bytes()==Path(b['artifact']).read_bytes()
 assert expected['prog8',workload]['metrics']['cycles']==expected['prog8-nosysinit',workload]['metrics']['cycles']and expected['prog8',workload]['footprint']['prg_bytes']-expected['prog8-nosysinit',workload]['footprint']['prg_bytes']==73
for tool in('oscar64','prog8'):
 path=Path('../sidetris-compiler-comparison')/pins[tool]['executable'if tool=='oscar64'else'jar'];assert digest(path)==pins[tool]['sha256'];files.append(path)
prototype=json.loads((w/'prototype.json').read_text());assert prototype['status']=='green'and prototype['prototype_only']and not prototype['shipped']and prototype['cases']==225
for p,sha in prototype['sha256'].items():assert digest(p)==sha,p
assert prototype['prg_bytes']==[293,289]and prototype['cycles']==[1930261,1801813]and prototype['hardware_peaks']==[6,4]
assert all(s['phases'][0]['cycles']-s['phases'][1]['cycles']==12*s['count']for s in prototype['samples'])
def frames(path):return re.findall(r'; zeropage_section_begin owner=[^\n]+ kind=static_frame[^\n]*\n.*?; zeropage_section_end owner=[^\n]+ kind=static_frame[^\n]*',path.read_text(),re.S)
before=Path(next(r['artifact']for r in builds if r['compiler']=='zeropage-static'and r['workload']=='nested')+'.asm');assert frames(before)==frames(w/'nested-late-prototype.asm')
assert len(list(w.glob('inline-stage-*.asm')))==2
for path in sorted(root.rglob('*')):
 if path.is_file():files.append(path)
for path in sorted(w.glob('*.py'))+sorted(w.glob('*.zig'))+sorted(w.glob('*.asm')):files.append(path)
files.extend(w/name for name in ('comparison.log','inline-probe.log','late-probe.log','late-assemble.log','prototype.log'))
files.extend([w/'prototype.json',w/'nested-late-prototype.prg',w/'nested-late-prototype.prg.labels',Path('scripts/run_call_calibration.py'),Path('scripts/prepare_call_calibration.py'),Path('scripts/call_calibration_measure.py'),Path('scripts/call_calibration_protocol.py'),Path('tests/perf/call_calibration_peddle.cpp'),Path('src/codegen/tass64/single_call_leaf.zig'),Path('src/codegen/tass64/pipeline.zig')])
# Freeze driver/source/checkpoint text, not live temporary src shims.
outputs={}
for path in [*sorted(w.glob('*.py')),*sorted(w.glob('*.zig')),*sorted(w.glob('*.asm'))]:outputs['round199-'+path.name]=path.read_text()
for rel in('all-builds.json','all-measurements.json','zeropage-measurements.json','source-manifest.json'):outputs['round199-'+rel]=(root/rel).read_text()
report=dict(status='green',compiler_changed=False,compiler_sha256=compiler,profiles=18,executed_protocol_calls=4242,unique_source_files=15,table=table,prototype=prototype,prototype_static_frames_equal=True,early_inline_stages=2,source_archive=source_rows,method='Fresh pinned source-equivalent RAM-input branch/leaf/nested comparison. ZeroPage static and stack remain separate; Oscar size/speed and Prog8 default/no_sysinit remain separate. Timed kernel cycles exclude real launcher/teardown and documented inert ROM setup/cleanup stubs outside timed kernels. All relevant inputs/outputs, poisoned working memory, canaries and stack balance are verified. ZP timed and lifecycle touches, lifecycle hardware peaks, software high-water/reservations and raw linker metadata remain separate. Different ABI/ZP policies are visible; this is not an equal-ZP-budget or overall compiler ranking. The separately labelled closed-branch inlining prototype passes225 result/timing cases and saves4B/12cy per iteration, but has no full source/ABI/freed-hardware certificate and is not shipped. Installed compiler and original/prior baselines stay unchanged.',sha256={str(p):digest(p)for p in files})
outputs['round199-compiler-comparison.json']=json.dumps(report,indent=2)+'\n'
for name,text in outputs.items():
 p=out/name
 if p.exists():assert p.read_text()==text,name
for name,text in outputs.items():
 p=out/name
 if not p.exists():p.write_text(text)
print(len(report['sha256']),'evidence hashes;',len(source_rows),'sources;',4242,'fresh comparison calls;',225,'diagnostic prototype calls; compiler unchanged')
