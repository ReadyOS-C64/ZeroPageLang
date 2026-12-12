import json,hashlib,shutil,subprocess,os
from pathlib import Path
w=Path('build/opt-after/round268');sha=lambda p:hashlib.sha256(Path(p).read_bytes()).hexdigest();build=json.load(open(w/'initial-build-proof.json'));assert all(sha(p)==h for p,h in build['production_sha256'].items());assert sha(w/'zp64c-after')==build['compiler_sha256']==sha(w/'zp64c-candidate')
assert 'All 1693 tests passed.'in(w/'unit-root.log').read_text();assert 'All 15 tests passed.'in(w/'unit-emu-runner.log').read_text();assert 'All 13 tests passed.'in(w/'unit-targeted.log').read_text();assert '74 fixtures'in(w/'sections.log').read_text()
assert sum(r['metrics']['pairs']for r in json.load(open(w/'native-proof.json'))['rows'])==80346
assert len(json.load(open(w/'adverse/proof.json'))['actual_opcode_faults'])==6 and 'unattributed hardware byte'in(w/'adverse/hardware-provenance-metadata.log').read_text()
assert json.load(open(w/'packet-proof.json'))['pairs']==4194304
assert json.load(open(w/'division-resources.json'))['status']=='green'
assert json.load(open(w/'vice/proof.json'))['steps']==8 and json.load(open(w/'controls.json'))['status']=='green'
bench=json.load(open(w/'benchmark-controls.json'));tasks=[(r['name'],r['source'],r['artifact'])for r in bench['rows']+bench['additional']]+[(r['name'],r['source'],r['after'])for r in json.load(open(w/'application-builds.json'))['rows']];assert len(tasks)==41
installed=Path('zig-out/bin/zp64c');prior=json.load(open('AgentWorking/optimization/round267-static-bridge-links.json'));assert sha(installed)==prior['compiler_after_sha256'];shutil.copy2(installed,w/'zp64c-before');shutil.copy2(w/'zp64c-after',installed);rows=[]
for i,(name,source,reference)in enumerate(tasks):
 image=w/'installed'/str(i)/'workload.prg';image.parent.mkdir(parents=True,exist_ok=True);p=subprocess.run([str(installed),'compile',source,'-o',str(image)],capture_output=True,text=True,env=dict(os.environ,ZEROPAGE_64TASS=str(Path('../zeropage-tooling/bin/64tass').resolve())));Path(str(image)+'.log').write_text(p.stdout+p.stderr);p.check_returncode()
 for suffix in('','.asm','.labels'):assert Path(reference+suffix).read_bytes()==Path(str(image)+suffix).read_bytes()
 maps=[json.load(open(str(p)+'.zpmap.json'))for p in[reference,image]]
 for m in maps:m['prg'].pop('path')
 assert maps[0]==maps[1];rows.append(dict(name=name,source=source,source_sha256=sha(source),reference=reference,installed_artifact=str(image),prg_sha256=sha(image)))
assert sha(installed)==build['compiler_sha256']and all(sha(p)==h for p,h in build['production_sha256'].items());(w/'installation.json').write_text(json.dumps(dict(status='green',installed_sha256=sha(installed),exact_installed_cli_emissions=41,rows=rows,current_native_pairs=80346,fresh_vice_steps=8,unchanged_full_app_vice_steps_transferred_by_identity=46,goal_status='active'),indent=2)+'\n');print('Installed R268,41normal CLI images/ASM/labels/full maps exact',sha(installed),flush=True)
