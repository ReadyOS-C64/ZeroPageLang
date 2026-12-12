"""Freeze zero-target-delta analysis facts, controls and complete baseline tiers."""
import difflib,json,re,sys
from pathlib import Path
sys.path.insert(0,'scripts');from run_call_calibration import sha
from optimization_report import TIMING_MODEL
w=Path('build/opt-after/round262');out=Path('AgentWorking/optimization');target=out/'round262-native-layout-proofs.json';prior_path=out/'round260-pointer-store-reuse.json';prior=json.load(open(prior_path));before=sha(w/'zp64c-before');after=sha(w/'zp64c-after')
assert before==prior['compiler_after_sha256']=='67c787358c010e70456feffdbd937be9f9801205156b5293d7f84f6199c98118'and after=='e6822e82649f33c830dd5b1b735cfde5dc79a65df53ba2ed6f69e79581c76cd1';assert sha('zig-out/bin/zp64c')in(before,after)
files={Path(__file__),w/'install.py',w/'final-audit.py',prior_path,Path('AgentWorking/optimization/round261-funnel-prototype.json')};proofs={};docs={}
for name in('compiler-build-evidence.json','host-runner-proof.json','benchmark-controls.json','application-builds.json','controls.json','compile-time.json','assembler-addresses.json','bounds-audit.json'):
 p=w/name;d=json.load(open(p));assert d['status']=='green',name
 for path,h in d.get('sha256',{}).items():assert sha(path)==h,(name,path);files.add(Path(path))
 files.add(p);docs[name]=d;proofs[name]=dict(path=str(p),sha256=sha(p))
build=docs['compiler-build-evidence.json'];assert build['binary_sha256']==after and build['host_build_mode']=='ReleaseSafe'and build['runtime_safety_checks'];assert 'All 1673 tests passed.'in(w/'unit-all.log').read_text()and'All 15 tests passed.'in(w/'unit-emu-runner.log').read_text()and'All 9 tests passed.'in(w/'unit-proof-final-debug.log').read_text()
for name,count in [('test_optimization_report.py',14),('test_byte_call_protocol.py',4),('test_real_call_calibration.py',4)]:assert re.search(r'Ran '+str(count)+r' tests.*\n\nOK',(w/(name+'.log')).read_text())
assert 'section marker verification passed: 74 fixtures'in(w/'sections.log').read_text();host=docs['host-runner-proof.json'];assert(host['host_metric_rows'],host['host_metric_rows_changed'],host['host_metric_rows_exact'])==(350,0,350)
assert len(docs['assembler-addresses.json']['rows'])==8;bounds=docs['bounds-audit.json'];assert(bounds['frames_with_named_objects'],bounds['named_objects'],bounds['code_sections'])==(121,495,128)and bounds['all_named_objects_and_source_code_enclose_actual_64tass_addresses']
assert docs['compile-time.json']['compiler_sha256']==dict(before=before,after=after)
bench=docs['benchmark-controls.json'];assert len(bench['rows'])==34 and bench['current_native_measurements']==0 and bench['compiler_sha256']==after
for r in bench['rows']:
 for suffix in('','.asm','.labels'):assert Path(r['artifact']+suffix).read_bytes()==Path(r['reference']+suffix).read_bytes()
 maps=[json.load(open(r[k]+'.zpmap.json'))for k in('artifact','reference')]
 for m in maps:m['prg'].pop('path')
 assert maps[0]==maps[1]
control=docs['controls.json'];assert control['compiler_sha256']==after and(control['source_archives_exact'],control['module_prgs_exact'],control['module_sidecars_exact'])==(117,103,818)and control['corpus_changed']==0 and control['corpus_delta']==dict(prg_bytes=0,host_cycles=0)
assert control['original_history']==dict(common_exact_inputs=321,size_delta=-6662,cycle_delta=-124761)
corpus=[json.load(open(w/'production'/('corpus-'+p+'.json')))for p in('before','after')];assert len(corpus[1])==356
for rows in corpus:
 for source,row in rows.items():
  assert sha(row['artifact'])==row['prg_sha256'];files.update(Path(row['artifact']+s)for s in('','.asm','.labels','.zpmap.json'))
for r in prior['source_archive']:
 assert sha(r['source'])==sha(r['archived_source'])==r['sha256'];files.update((Path(r['source']),Path(r['archived_source'])))
oldbuild=json.load(open('build/opt-after/round260/compiler-build-evidence.json'));sources={p for p in Path('src').rglob('*')if p.is_file()and p.suffix in('.zig','.asm')};assert sources=={Path(p)for p in build['sha256']}and len(sources)==258
paths=sorted(Path(p)for p,h in build['sha256'].items()if oldbuild['sha256'].get(p)!=h);assert set(map(str,paths))=={'src/codegen/tass64/absolute_index_bounds.zig','src/codegen/tass64/leaf_region_layout.zig','src/codegen/tass64/source_access_ranges.zig'}
outputs={};patch=''
for p in paths:
 old=w/'pre-source'/p
 if str(p)in oldbuild['sha256']:assert sha(old)==oldbuild['sha256'][str(p)];oldtext=old.read_text();oldname='a/'+str(p)
 else:assert not old.exists();oldtext='';oldname='/dev/null'
 outputs['round262-code-'+p.name]=p.read_text();patch+=''.join(difflib.unified_diff(oldtext.splitlines(keepends=True),p.read_text().splitlines(keepends=True),fromfile=oldname,tofile='b/'+str(p)))
outputs['round262-implementation.patch']=patch
for name,p in [('design',Path('AgentWorking/NATIVE_LAYOUT_PROOFS_R262.md')),('next-plan',Path('AgentWorking/NEXT_FEATURE_PLAN.md'))]:outputs['round262-'+name+'.md']=p.read_text();files.add(p)
for p in sorted(w.glob('*.py')):outputs['round262-audit-'+p.name]=p.read_text()
for phase,rows in zip(('before','after'),corpus):
 meta=dict(format='zeropage-optimization-v1',round=262,phase=phase,compiler_sha256=before if phase=='before'else after,timing_model=TIMING_MODEL,execution_provenance='Fresh checked compiler/full350host/74sections/34ABIcontrols/3fullapps. All356PRG/ASM/labels/maps exactR260; prior native/VICE7070profile2048paired evidence explicitly transfers by identity, no fresh target timing/VICE or improvement claim.8assembler expression pairs and495object/128code interval audit plus newsourceproof tests.'if phase=='after'else'Accepted R260 original321/prior356/additive35/profile/app/regression histories retained; R261separate unaccepted prototype.')
 outputs['round262-'+phase+'.jsonl']='\n'.join(json.dumps(r,sort_keys=True)for r in[meta,*[rows[s]for s in sorted(rows)]])+'\n'
for name,key in [('benchmark-controls','benchmark-controls.json'),('costs-and-controls','controls.json'),('layout-intervals','bounds-audit.json')]:outputs['round262-'+name+'.json']=json.dumps(docs[key],indent=2)+'\n'
for p in w.rglob('*'):
 if p.is_file()and p.name not in('installation.json','record.log','audit.log','install.log','final-installed-audit.json')and'installed-smoke'not in p.parts and'__pycache__'not in p.parts:files.add(p)
files.update(sources);files.update(Path(p)for p in('build.zig','docs/abi.md','docs/memory-model.md','AgentWorking/FUNNEL_SHIFT_R261.md'));files.update(Path('AgentWorking')/p for p in('LEARNINGS.md','SESSION_NOTES.md','OPTIMIZATION_FINDINGS.md','OPTIMIZATION_ROADMAP.md'))
check='--check'in sys.argv
for name,value in outputs.items():
 p=out/name
 if check:assert p.read_text()==value,p
 else:p.write_text(value)
 files.add(p)
record=dict(format='zeropage-optimization-round-v1',round=262,status='verified',goal_status='active',compiler_before_sha256=before,compiler_after_sha256=after,compiler_mode='ReleaseSafe',runtime_safety_checks=True,prior_record=str(prior_path),source_deltas=list(map(str,paths)),proofs=proofs,original_history=control['original_history'],source_archive=prior['source_archive'],additive_inputs=35,root_unit_tests=1673,runner_unit_tests=15,targeted_debug_tests=9,substantive_new_tests=6,current_native_timing_pairs=0,current_vice_steps=0,prior_vice_steps_transferred=46,corpus_inputs=356,changed_images=0,improved_host_inputs=0,corpus_round_delta=control['corpus_delta'],original_round_delta=control['original_round_delta'],additive_round_delta=control['additive_round_delta'],current_benchmark_emissions=34,fresh_unchanged_profile_timing_cases=0,named_objects_cross_audited=495,named_frames_cross_audited=121,code_sections_cross_audited=128,claims='Analysis support, zero target cycle/size/RAM delta. Checked16bit absolute indexed widths/legalNMOS modes and numeric low/high data byte selection; new conditional original-owned-scalar pointer/int view extents for bothsourceframeconventions, no native permission/old gate relaxed.495named objects/121frames/128code spans enclose actualassembleraddresses,8actualassemblerpairs,1673+15units/9Debug/fullhost/74sections. All356images/ASM/labels/full maps and350timings exactR260, all34static-stack/public/module controls retained. Explicit accepted native/VICE/profile timing/resource transfer by identity, zero fresh target run claimed. Original/prior/additive/sourcearchive/module/sidecar/regressions retained. R261funnel prototype gains remain unaccepted, no installed Spreadsheet gain. Nextgeneric source/native funnel recipe and precise fixed-code safety; do not strip configuration, trust hints or narrow source domains. Local noisy host costs separate. Goalactive/mainthread/no gitmutation.',sha256={str(p):sha(p)for p in sorted(files)})
if check:assert json.load(open(target))==record
else:target.write_text(json.dumps(record,indent=2)+'\n')
print('R262 frozen audit green',len(record['sha256']),'hashes; zero targetdelta; history',control['original_history'],flush=True)
