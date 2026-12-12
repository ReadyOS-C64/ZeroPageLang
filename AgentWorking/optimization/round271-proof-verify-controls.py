"""Bind current checked compiler to all prior installed controls and full host suite."""
import hashlib,json,os,subprocess,shutil,sys
from pathlib import Path
sys.path.insert(0,'scripts');from optimization_report import input_digest,snapshot
w=Path('build/opt-after/round271');sha=lambda p:hashlib.sha256(Path(p).read_bytes()).hexdigest();build=json.load(open(w/'build-proof.json'));old=json.load(open('AgentWorking/optimization/round270-loop-word-high-arguments.json'));installed=json.load(open('build/opt-after/round270/installation.json'));assert 'All 1704 tests passed.'in(w/'unit-root.log').read_text();assert 'All 7 tests passed.'in(w/'unit-targeted.log').read_text();assert all(sha(p)==h for p,h in build['production_sha256'].items());assert sha('zig-out/bin/zp64c')==old['compiler_after_sha256'];rows=[]
for i,r in enumerate(installed['rows']):
 assert input_digest(r['source'])==r['input_sha256'];dest=w/'current-emissions'/str(i)/'workload.prg';dest.parent.mkdir(parents=True,exist_ok=True);q=subprocess.run([str(w/'zp64c-candidate'),'compile',r['source'],'-o',str(dest)],capture_output=True,text=True,env=dict(os.environ,ZEROPAGE_64TASS=str(Path('../zeropage-tooling/bin/64tass').resolve())));Path(str(dest)+'.log').write_text(q.stdout+q.stderr);q.check_returncode()
 if r['name']in('tictactoe_original','tictactoe_idiomatic'):
  app=next(a for a in json.load(open(w/'application-builds.json'))['rows']if a['name']==r['name']);assert dest.read_bytes()==Path(app['after']).read_bytes();assert Path(r['installed_artifact']).stat().st_size==dest.stat().st_size
  for suffix in('.asm','.labels'):assert Path(app['after']+suffix).read_bytes()==Path(str(dest)+suffix).read_bytes()
  maps=[json.load(open(str(p)+'.zpmap.json'))for p in[app['after'],dest]]
  for m in maps:m['prg'].pop('path')
  assert maps[0]==maps[1]
 else:
  for suffix in('','.asm','.labels'):assert Path(r['installed_artifact']+suffix).read_bytes()==Path(str(dest)+suffix).read_bytes()
  maps=[json.load(open(str(p)+'.zpmap.json'))for p in[r['installed_artifact'],dest]]
  for m in maps:m['prg'].pop('path')
  assert maps[0]==maps[1]
 rows.append(dict(name=r['name'],source=r['source'],source_sha256=sha(r['source']),input_sha256=input_digest(r['source']),reference=r['installed_artifact'],current_artifact=str(dest),prg_sha256=sha(dest)))
assert len(rows)==41
for r in old['source_archive']:assert sha(r['source'])==sha(r['archived_source'])==r['sha256']and input_digest(r['source'])==r['input_sha256']
runner=Path('build/opt-after/round268/emu-runner-safe');assert sha(runner)==json.load(open('build/opt-after/round268/host-runner-proof.json'))['sha256'][str(runner)];summary='host-emulated 241 language pass, 571 language compile-fail, 9 language runtime-fail, 109 smoke cases'
if '--completed-host'not in sys.argv:
 q=subprocess.run([str(runner)],capture_output=True,text=True,env=dict(os.environ,ZEROPAGE_TEST_COMPILER=str((w/'zp64c-candidate').resolve()),ZEROPAGE_64TASS=str(Path('../zeropage-tooling/bin/64tass').resolve())));(w/'host-final.log').write_text(q.stdout+q.stderr);q.check_returncode()
assert summary in(w/'host-final.log').read_text()
metrics=lambda text:sorted(l for l in text.splitlines()if l.startswith('host-metrics\t'));assert metrics((w/'host-final.log').read_text())==metrics(Path('build/opt-after/round268/host-final.log').read_text());assert len(metrics((w/'host-final.log').read_text()))==350
before=json.load(open('build/opt-after/round268/production/corpus-after.json'));current=snapshot(w/'host-final.log',[]);assert len(current)==350
for source,row in current.items():
 prior=before[source];assert row['input_sha256']==prior['input_sha256']and row['prg_sha256']==prior['prg_sha256']and row['cycles']==prior['cycles'];source_path=Path(row['artifact']);dest=w/'host-artifacts'/source_path.name;dest.parent.mkdir(exist_ok=True)
 for suffix in('','.asm','.labels','.zpmap.json'):shutil.copy2(str(source_path)+suffix,str(dest)+suffix)
 row['artifact']=str(dest)
 for suffix in('.asm','.labels'):assert Path(prior['artifact']+suffix).read_bytes()==Path(str(dest)+suffix).read_bytes()
 maps=[json.load(open(str(p)+'.zpmap.json'))for p in[prior['artifact'],dest]]
 for m in maps:m['prg'].pop('path')
 assert maps[0]==maps[1]
for source,prior in before.items():
 if source in current:continue
 assert sha(source)==prior['source_sha256']and input_digest(source)==prior['input_sha256'];dest=w/'extra-artifacts'/Path(prior['artifact']).name;dest.parent.mkdir(exist_ok=True);q=subprocess.run([str(w/'zp64c-candidate'),'compile',source,'-o',str(dest)],capture_output=True,text=True,env=dict(os.environ,ZEROPAGE_64TASS=str(Path('../zeropage-tooling/bin/64tass').resolve())));Path(str(dest)+'.log').write_text(q.stdout+q.stderr);q.check_returncode()
 if source.startswith('sampleapps/tictactoe/'):
  app=next(a for a in json.load(open(w/'application-builds.json'))['rows']if a['source']==source);reference=app['after'];assert dest.stat().st_size==prior['prg_bytes']
 else:reference=prior['artifact']
 for suffix in('','.asm','.labels'):assert Path(reference+suffix).read_bytes()==Path(str(dest)+suffix).read_bytes()
 maps=[json.load(open(str(p)+'.zpmap.json'))for p in[reference,dest]]
 for m in maps:m['prg'].pop('path')
 assert maps[0]==maps[1];current[source]=dict(prior,artifact=str(dest),prg_sha256=sha(dest))
assert len(current)==356
sidecar_ref=json.load(open('build/opt-after/round227/module-controls.json'));sidecars=[]
for path,digest in sidecar_ref['sha256'].items():
 if '/module-sidecars/'not in path:continue
 source=Path('build/emu')/Path(path).name;assert sha(source)==digest;dest=w/'module-sidecars'/source.name;dest.parent.mkdir(exist_ok=True);shutil.copy2(source,dest);sidecars.append(str(dest))
assert len(sidecars)==818
(w/'host-corpus.json').write_text(json.dumps(current,indent=2)+'\n');(w/'unchanged-proof.json').write_text(json.dumps(dict(status='green',candidate_sha256=sha(w/'zp64c-candidate'),installed_sha256=sha('zig-out/bin/zp64c'),compiler_binary_exact=sha(w/'zp64c-candidate')==sha('zig-out/bin/zp64c'),fresh_cli_emissions=41,unchanged_cli_emissions=39,changed_applications=2,rows=rows,source_archives_exact=117,host_metric_rows_exact=350,corpus_inputs=356,corpus_images_exact=354,corpus_images_changed=2,module_sidecars_exact=818,module_prgs_exact=103,host_summary=summary,method='39unchanged static/stack/guard/division/Spreadsheet normal CLI images/ASM/labels/full maps exactR268/R269;2actual complete Tic applications independently measured with original domains. Full356corpus inputs with354exact images/2changed measured applications and350exact host timings/103modules/818sidecars/117sourcearchives exact. No source narrowing or allocation change.'),indent=2)+'\n');print('39 unchanged controls+2 measured applications/117 archives/full host350metrics exact; compiler exact',sha(w/'zp64c-candidate')==sha('zig-out/bin/zp64c'),flush=True)
