"""Freeze source-bound results and independently rederive all baseline tiers."""
import difflib,json,re,sys
from pathlib import Path
sys.path.insert(0,'scripts')
from run_call_calibration import sha
from optimization_report import TIMING_MODEL
w=Path('build/opt-after/round259');out=Path('AgentWorking/optimization');target=out/'round259-literal-formal-reads.json';prior_path=out/'round258-pure-application-regions.json';prior=json.load(open(prior_path));before=sha(w/'zp64c-before');after=sha(w/'zp64c-after')
assert before==prior['compiler_after_sha256']=='035c21da197953b3c7c0765a771afe9aaf2e40a67686a97b7dd750ebf8f68ec0'
assert after=='98c39850b4a47e09384aae1d7c24c09722dcb99c66571ed4f0a199e9e992e5eb'and sha('zig-out/bin/zp64c')in(before,after)
files={Path(__file__),w/'install.py',w/'final-audit.py',prior_path};proofs={};docs={}
for name in('compiler-build-evidence.json','host-runner-proof.json','native-proof.json','focused-proof.json','binding-proof.json','adverse.json','benchmark-controls.json','application-builds.json','controls.json','compile-time.json','vice/proof.json'):
 p=w/name;d=json.load(open(p));assert d['status']=='green',name
 for path,h in d.get('sha256',{}).items():assert sha(path)==h,(name,path);files.add(Path(path))
 files.add(p);docs[name]=d;proofs[name]=dict(path=str(p),sha256=sha(p))
build=docs['compiler-build-evidence.json'];assert build['binary_sha256']==after and build['host_build_mode']=='ReleaseSafe'and build['runtime_safety_checks']
for log,count in [('unit-all.log',1663),('unit-emu-runner.log',15),('unit-literal-final-debug.log',7),('unit-index-debug.log',1),('unit-register-loop-debug.log',1),('unit-runtime-bounds-debug.log',1)]:assert f'All {count} tests passed.'in(w/log).read_text(),log
for name,count in [('test_optimization_report.py',14),('test_byte_call_protocol.py',4),('test_real_call_calibration.py',4)]:assert re.search(r'Ran '+str(count)+r' tests.*\n\nOK',(w/(name+'.log')).read_text())
assert 'section marker verification passed: 74 fixtures'in(w/'sections.log').read_text()
host=docs['host-runner-proof.json'];assert(host['host_metric_rows'],host['host_metric_rows_changed'],host['host_metric_rows_exact'])==(350,0,350)
native=docs['native-proof.json'];focused=docs['focused-proof.json'];assert native['total_pairs']==1492518 and focused['total_pairs']==163840
expected={'original':{'renderer':[97970072,94984088],'startup':[949152,928416],'keys':[23270301,22778469],'kernels':[56341651,56341651]},'idiomatic':{'renderer':[98965400,95979416],'startup':[948704,927968],'keys':[23258575,22766743],'kernels':[56435554,56435554]}}
for r in native['rows']:
 for mode,m in r['modes'].items():assert m['cycles']==expected[r['name']][mode]and m['regressions']==0 and m['actual_raw_hardware_byte_differences']==0 and m['hardware_peak'][0]==m['hardware_peak'][1]
for r in focused['rows']:assert r['result']['regressions']==0 and r['result']['delta_range']==[-72,-72]and r['result']['actual_raw_hardware_byte_differences']==0
assert len(docs['adverse.json']['rows'])==2 and docs['vice/proof.json']['steps']==46
assert docs['compile-time.json']['compiler_sha256']==dict(before=before,after=after)
bench=docs['benchmark-controls.json'];assert len(bench['rows'])==34 and bench['current_native_measurements']==0 and bench['compiler_sha256']==after
for r in bench['rows']:
 for suffix in('','.asm','.labels'):assert Path(r['artifact']+suffix).read_bytes()==Path(r['reference']+suffix).read_bytes()
 maps=[json.load(open(r[k]+'.zpmap.json'))for k in('artifact','reference')]
 for m in maps:m['prg'].pop('path')
 assert maps[0]==maps[1]
control=docs['controls.json'];assert control['compiler_sha256']==after and(control['source_archives_exact'],control['module_prgs_exact'],control['module_sidecars_exact'])==(117,103,818)and control['corpus_changed']==2 and control['corpus_delta']==dict(prg_bytes=0,host_cycles=0)
assert control['original_history']==dict(common_exact_inputs=321,size_delta=-6662,cycle_delta=-124761)
corpus=[json.load(open(w/'production'/('corpus-'+p+'.json')))for p in('before','after')];assert len(corpus[1])==356
for rows in corpus:
 for source,row in rows.items():
  assert sha(row['artifact'])==row['prg_sha256'];files.update(Path(row['artifact']+s)for s in('','.asm','.labels','.zpmap.json'))
for r in prior['source_archive']:
 assert sha(r['source'])==sha(r['archived_source'])==r['sha256'];files.update((Path(r['source']),Path(r['archived_source'])))
oldbuild=json.load(open('build/opt-after/round258/compiler-build-evidence.json'));sources={p for p in Path('src').rglob('*')if p.is_file()and p.suffix in('.zig','.asm')};assert sources=={Path(p)for p in build['sha256']}and len(sources)==256
paths=sorted(Path(p)for p,h in build['sha256'].items()if oldbuild['sha256'].get(p)!=h)
assert set(map(str,paths))=={'src/byte_range_tests.zig','src/codegen/tass64/byte_ranges.zig','src/codegen/tass64/leaf_region_layout.zig','src/codegen/tass64/literal_formal_reads.zig','src/codegen/tass64/literal_formal_values.zig','src/codegen/tass64/loop_formal_invariants.zig','src/codegen/tass64/loop_word_recurrence.zig','src/codegen/tass64/pipeline.zig','src/literal_formal_values_tests.zig','src/loop_scratch_sinking_tests.zig','src/loop_word_recurrence_tests.zig','src/root.zig'}
outputs={};patch=''
for p in paths:
 old=w/'pre-source'/p
 if str(p)in oldbuild['sha256']:assert sha(old)==oldbuild['sha256'][str(p)];oldtext=old.read_text();oldname='a/'+str(p)
 else:assert not old.exists();oldtext='';oldname='/dev/null'
 outputs['round259-code-'+p.name]=p.read_text();patch+=''.join(difflib.unified_diff(oldtext.splitlines(keepends=True),p.read_text().splitlines(keepends=True),fromfile=oldname,tofile='b/'+str(p)))
outputs['round259-implementation.patch']=patch
for name,p in [('design',Path('AgentWorking/LITERAL_FORMAL_VALUES_R259.md')),('next-plan',Path('AgentWorking/NEXT_FEATURE_PLAN.md'))]:outputs['round259-'+name+'.md']=p.read_text();files.add(p)
for p in sorted(w.glob('*.py')):outputs['round259-audit-'+p.name]=p.read_text()
for phase,rows in zip(('before','after'),corpus):
 meta=dict(format='zeropage-optimization-v1',round=259,phase=phase,compiler_sha256=before if phase=='before'else after,timing_model=TIMING_MODEL,execution_provenance='Final checked normal CLI/full350host/74sections;1492518normal+163840focused actual native pairs and46full-app VICEsteps on byte-identical measured images. Host-only prefilter and test-only final changes transfer exact image CPU evidence explicitly;34ABIcontrols exactR258 transfer7070profile/2048paired timings/resources, no fresh unchanged timing claim.'if phase=='after'else'Accepted R258 corpus; saved original321/prior/additive35 and all profile/app/regression histories retained.')
 outputs['round259-'+phase+'.jsonl']='\n'.join(json.dumps(r,sort_keys=True)for r in[meta,*[rows[s]for s in sorted(rows)]])+'\n'
for name,key in [('benchmark-controls','benchmark-controls.json'),('costs-and-controls','controls.json'),('native-measurements','native-proof.json'),('focused-measurements','focused-proof.json')]:outputs['round259-'+name+'.json']=json.dumps(docs[key],indent=2)+'\n'
for p in w.rglob('*'):
 if p.is_file()and p.name not in('installation.json','record.log','audit.log','install.log','final-installed-audit.json')and'installed-smoke'not in p.parts and'__pycache__'not in p.parts:files.add(p)
files.update(sources);files.update(Path(p)for p in('build.zig','docs/abi.md','docs/memory-model.md'));files.update(Path('AgentWorking')/p for p in('LEARNINGS.md','SESSION_NOTES.md','OPTIMIZATION_FINDINGS.md','OPTIMIZATION_ROADMAP.md'))
check='--check'in sys.argv
for name,value in outputs.items():
 p=out/name
 if check:assert p.read_text()==value,p
 else:p.write_text(value)
 files.add(p)
record=dict(format='zeropage-optimization-round-v1',round=259,status='verified',goal_status='active',compiler_before_sha256=before,compiler_after_sha256=after,compiler_mode='ReleaseSafe',runtime_safety_checks=True,prior_record=str(prior_path),source_deltas=list(map(str,paths)),proofs=proofs,original_history=control['original_history'],source_archive=prior['source_archive'],additive_inputs=35,root_unit_tests=1663,runner_unit_tests=15,targeted_debug_tests=10,substantive_new_tests=7,native_pairs=1492518,focused_native_pairs=163840,total_native_pairs=1656358,corpus_inputs=356,changed_images=2,improved_host_inputs=0,corpus_round_delta=control['corpus_delta'],original_round_delta=control['original_round_delta'],additive_round_delta=control['additive_round_delta'],vice_steps=46,current_benchmark_emissions=34,fresh_unchanged_profile_timing_cases=0,complete_application_cycles=expected,claims='Closed immutable private pointer-formal values replace direct reads with equal immediate operands; full pointer types/source storage/staging/publication/calls/arithmetic/writes retained.648cycles/board; renderer3.047853/3.017200%fewer, startup2.184687/2.185719%, keys2.113561/2.114627%, kernels exact.8instruction bytes become8fill, no loaded/working/arena/ZP/HWpeak saving. Actual rawCPU/SP/flags/fullparams/orderedwrites/finalRAM/IO/HW/realJSR/RTS ownpayloads;2actualfaults reject. Final fresh images equal measured images after host-only prefilter/test-only changes: explicit identity transfer, no rerun claimed. Failed focused report writer independently repaired/audited without failed target acceptance; diagnostic history retained. All34static-stack controls exact;7070profile/2048paired timings/resources transfer by identity. Original/prior/additive/archive/module/sidecar/regressions retained. Local compile costs separate. Next cohesive loop-payload/address/call or meaningful software-stack work, no census campaign. Goal active/mainthread/no git mutation.',sha256={str(p):sha(p)for p in sorted(files)})
if check:assert json.load(open(target))==record
else:target.write_text(json.dumps(record,indent=2)+'\n')
print('R259 frozen audit green',len(record['sha256']),'hashes',control['original_history'],flush=True)
