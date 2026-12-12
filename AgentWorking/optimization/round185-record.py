"""Freeze pinned comparison; no compiler change is claimed in this round."""
import json,sys
from pathlib import Path
if not __debug__:raise SystemExit('Verification requires assertions')
sys.path.insert(0,'scripts')
from optimization_report import digest
w=Path('build/opt-after/round185');out=Path('AgentWorking/optimization');calls=w/'calls';before=Path('build/opt-after/round151/calls-portable');current=Path('build/opt-after/round184');compiler=current/'zp64c-after';read=lambda p:json.loads(Path(p).read_text());frozen=read(out/'round184-idempotent-pointer-stores.json');assert digest(compiler)==frozen['compiler_after_sha256']==digest(calls/'zp64c-frozen')==digest(Path('zig-out/bin/zp64c'))
primary=read(calls/'all-measurements.json');builds=read(calls/'all-builds.json');previous=read(before/'all-measurements.json');oldbuilds=read(before/'all-builds.json');controls=read(current/'controls-measurements.json');controlbuilds=read(current/'controls-after-builds.json');oldcontrols=read(Path('build/opt-after/round151/control-measurements.json'));profiles=read(w/'profiles.json')
assert primary['status']==controls['status']==profiles['status']=='green'
assert len(primary['rows'])==18 and sum(r['cases']for r in primary['rows'])==4242
assert len(controls['rows'])==6 and sum(r['cases']for r in controls['rows'])==1414
assert profiles['paired_protocol_cases']==54
library=Path('build/opt-after/round151/calibration-peddle-built.dylib');assert primary['runner_sha256']==controls['runner_sha256']==digest(library)and primary['manifest_sha256']==digest(calls/'all-builds.json')
files=[Path(__file__),w/'profile.py',w/'profile.log',w/'profiles.json',compiler,library,calls/'zp64c-frozen',calls/'all-measurements.json',calls/'all-measurements.log',calls/'all-builds.json',calls/'zeropage-measurements.json',calls/'zeropage-builds.json',calls/'internal-first.json',calls/'source-manifest.json',before/'all-measurements.json',before/'all-builds.json',current/'controls-measurements.json',current/'controls-after-builds.json',Path('build/opt-after/round151/control-measurements.json'),out/'round184-idempotent-pointer-stores.json',out/'round184-final-audit.json',out/'round151-calling-calibration.json']
files.extend(Path(p)for p in('scripts/run_call_calibration.py','scripts/prepare_call_calibration.py','scripts/call_calibration_measure.py','scripts/call_calibration_protocol.py','tests/perf/call_calibration_peddle.cpp'))
sourcepaths=set();changes=[];ratios=[];rows=[]
def compact(r):
 f=r['footprint'];return dict(compiler=r['compiler'],workload=r['workload'],cases=r['cases'],prg_bytes=f['prg_bytes'],cycles=r['metrics']['cycles'],instructions=r['metrics']['instructions'],timed_zero_page=sum(b-a for a,b in f['timed_zp_bytes']),total_distinct_zero_page=f['total_distinct_zp_bytes'],working_ram=f['linker'].get('resident_working_bytes'),linker=f['linker'],hardware_peak=r['metrics']['peak_hardware_stack_additional_bytes'],software_stack=f.get('software_stack'),software_written_high_water=f.get('software_stack_written_high_water'),ordinary_outside_loaded_lifecycle_writes=f['ordinary_outside_loaded_lifecycle_writes'])
for now,old,build,oldbuild in zip(primary['rows'],previous['rows'],builds,oldbuilds,strict=True):
 key=(now['compiler'],now['workload']);assert key==(old['compiler'],old['workload'])==(build['compiler'],build['workload'])==(oldbuild['compiler'],oldbuild['workload'])
 p=Path(build['artifact']);s=Path(build['source']);assert digest(p)==now['prg_sha256']==build['files']['workload.prg']and digest(s)==build['source_sha256']==oldbuild['source_sha256'];sourcepaths.add(s)
 assert int.from_bytes(p.read_bytes()[:2],'little')+p.stat().st_size-2<0xc000
 files.extend(q for q in p.parent.iterdir()if q.is_file());files.extend((s,Path(oldbuild['artifact'])))
 if key[0].startswith('zeropage'):
  assert build['compiler_sha256']==digest(compiler)
  ref=next(v for v in read(current/'calls/zeropage-measurements.json')['rows']if(v['compiler'],v['workload'])==key)
  for field in ('prg_sha256','metrics','footprint','cases_detail'):assert now[field]==ref[field]
  changes.append(dict(compiler=key[0],workload=key[1],prg_bytes=[r['footprint']['prg_bytes']for r in (old,now)],cycles=[r['metrics']['cycles']for r in(old,now)],fewer_bytes_percent=100*(1-now['footprint']['prg_bytes']/old['footprint']['prg_bytes']),fewer_cycles_percent=100*(1-now['metrics']['cycles']/old['metrics']['cycles'])))
  for target in ('oscar64-size','prog8','prog8-nosysinit'):
   other=next(r for r in primary['rows']if(r['compiler'],r['workload'])==(target,key[1]));ratios.append(dict(compiler=key[0],workload=key[1],against=target,cycles_ratio=now['metrics']['cycles']/other['metrics']['cycles'],prg_bytes_ratio=now['footprint']['prg_bytes']/other['footprint']['prg_bytes']))
 else:
  assert build['compiler_sha256']==oldbuild['compiler_sha256']and build['files']==oldbuild['files']
  for field in ('prg_sha256','metrics','footprint','cases_detail'):assert now[field]==old[field],(key,field)
 rows.append(compact(now))
for now,old,build in zip(controls['rows'],oldcontrols['rows'],controlbuilds,strict=True):
 assert (now['compiler'],now['workload'])==(old['compiler'],old['workload'])==(build['compiler'],build['workload']);assert build['compiler_sha256']==digest(compiler)and digest(build['source'])==build['source_sha256'];assert digest(build['artifact'])==now['prg_sha256']
 sourcepaths.add(Path(build['source']));rows.append(compact(now));files.extend([Path(build['source']),*[Path(str(build['artifact'])+suffix)for suffix in ('','.asm','.labels','.zpmap.json')]])
 # These controls are retained from the SHA-verified R184 timing run.
 for p in (current/'controls-measurements.json',current/'controls-after-builds.json'):assert frozen['sha256'][str(p)]==digest(p)
for filename,sha in profiles['sha256'].items():assert digest(filename)==sha
pins=Path('../sidetris-compiler-comparison/TOOLCHAINS.json');tools=read(pins);files.append(pins)
for name,field in(('oscar64','executable'),('prog8','jar')):
 p=pins.parent/tools[name][field];assert digest(p)==tools[name]['sha256'];files.append(p)
headers=pins.parent/'tools/oscar64/include';files.extend(p for p in sorted(headers.rglob('*'))if p.is_file());assert headers.is_dir()
source_rows=[];outputs={}
for i,s in enumerate(sorted(sourcepaths)):
 target=out/('round185-source-'+str(i)+'-'+s.name);outputs[target.name]=s.read_text();source_rows.append(dict(source=str(s),source_sha256=digest(s),archived_source=str(target)));files.append(s)
assert len(source_rows)==21
report=dict(status='green',compiler_changed=False,compiler_sha256=digest(compiler),fresh_primary_protocol_calls=4242,additional_instruction_profile_executions=54,retained_r184_default_control_calls=1414,reproduced_competitor_images=12,source_archive=source_rows,rows=rows,changes_since_r151=changes,comparisons=ratios,primary=primary,default_controls=controls,profiles=profiles,tool_pins=tools,method='Pinned, like-for-like source algorithms and ordinary RAM ports with normal inner optimization: ZeroPage explicit static benchmark plus default-static or explicit-stack helpers; Oscar64 only benchmark marked noinline, native Os/O3; Prog8 basicsafe stock/no_sysinit. Actual SYS startup and teardown remain outside timed benchmark-to-RTS interval. Fixed launcher ROM shims allowed only outside timing. All original source SHA values match R151; all twelve counterpart PRGs and every per-case metric/footprint reproduce R151 exactly. Current six ZeroPage images/metrics reproduce frozen R184. Both ZeroPage conventions and the separate source-policy default controls are retained. No new compiler optimization or latest-toolchain/general parity claim. Repeated profile inputs and retained prior controls are separate from fresh primary calls.',sha256={str(p):digest(p)for p in files})
outputs.update({'round185-pinned-calling-comparison.json':json.dumps(report,indent=2)+'\n','round185-profile.py':(w/'profile.py').read_text(),'round185-profiles.json':(w/'profiles.json').read_text(),'round185-record.py':Path(__file__).read_text(),'round185-source-content.json':json.dumps(dict(status='green',sources=len(source_rows),rows=source_rows),indent=2)+'\n'})
for name,text in outputs.items():
 if(out/name).exists():assert(out/name).read_text()==text,name
for name,text in outputs.items():
 if not(out/name).exists():
  with(out/name).open('x')as f:f.write(text)
(w/'summary.json').write_text(json.dumps(report,indent=2)+'\n')
print('Frozen pinned comparison:4242 fresh primary calls,54 repeated instruction profiles,1414 retained R184 control calls,12 reproduced competitor PRGs,21 source copies; compiler unchanged.')
for r in rows:print(r['compiler'],r['workload'],r['prg_bytes'],r['cycles'],r['timed_zero_page'],r['hardware_peak'])
