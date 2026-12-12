"""Install only the fully verified candidate; bind fresh installed CLI output."""
import hashlib,json,os,shutil,subprocess
from pathlib import Path
w=Path('build/opt-after/round266')
def sha(p):return hashlib.sha256(Path(p).read_bytes()).hexdigest()
build=json.loads((w/'initial-build-proof.json').read_text());assert sha(w/'zp64c-after')==build['compiler_sha256']==sha(w/'zp64c-candidate');assert all(sha(p)==h for p,h in build['production_sha256'].items())
assert 'All 1686 tests passed.'in(w/'unit-root.log').read_text();assert 'All 15 tests passed.'in(w/'unit-emu-runner.log').read_text();assert 'All 7 tests passed.'in(w/'unit-targeted.log').read_text()
assert json.loads((w/'native-proof.json').read_text())['pairs']==1656358
assert json.loads((w/'controls.json').read_text())['status']=='green';assert json.loads((w/'vice/proof.json').read_text())['steps']==46;assert json.loads((w/'adverse/proof.json').read_text())['status']=='green';assert 'unattributed hardware byte' in(w/'adverse/hardware-provenance-metadata.log').read_text();assert '74 fixtures'in(w/'sections.log').read_text()
installed=Path('zig-out/bin/zp64c');prior=json.loads(Path('AgentWorking/optimization/round264-literal-stack-guards.json').read_text());assert sha(installed)==prior['compiler_after_sha256']==sha(w/'zp64c-before')
bench=json.loads((w/'benchmark-controls.json').read_text());tasks=[(r['name'],r['source'],r['artifact'])for r in bench['rows']]+[(r['name'],r['source'],r['artifact'])for r in bench['additional']]+[(r['name'],r['source'],r['after'])for r in json.loads((w/'application-builds.json').read_text())['rows']];assert len(tasks)==41
shutil.copy2(w/'zp64c-after',installed);assert sha(installed)==build['compiler_sha256'];rows=[]
for i,(name,source,reference)in enumerate(tasks):
 out=w/'installed'/str(i)/'workload.prg';out.parent.mkdir(parents=True,exist_ok=True);p=subprocess.run([str(installed),'compile',source,'-o',str(out)],capture_output=True,text=True,env=dict(os.environ,ZEROPAGE_64TASS=str(Path('../zeropage-tooling/bin/64tass').resolve())));Path(str(out)+'.log').write_text(p.stdout+p.stderr);p.check_returncode()
 for suffix in('','.asm','.labels'):assert Path(str(reference)+suffix).read_bytes()==Path(str(out)+suffix).read_bytes(),(name,suffix)
 maps=[json.loads(Path(str(p)+'.zpmap.json').read_text())for p in[reference,out]]
 for m in maps:m['prg'].pop('path')
 assert maps[0]==maps[1],name
 rows.append(dict(name=name,source=source,source_sha256=sha(source),reference=reference,installed_artifact=str(out),prg_sha256=sha(out)))
assert all(sha(p)==h for p,h in build['production_sha256'].items())and sha(installed)==build['compiler_sha256']
(w/'installation.json').write_text(json.dumps(dict(status='green',installed_sha256=sha(installed),exact_installed_cli_emissions=len(rows),rows=rows,fresh_vice_steps=46,fresh_native_pairs=1656358,goal_status='active'),indent=2)+'\n');print('Installed checked R266; all41installed normal CLI images/ASM/labels/full resource maps exact',sha(installed),flush=True)
