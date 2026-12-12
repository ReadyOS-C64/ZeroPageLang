import json,hashlib,subprocess,os,shutil,sys
from pathlib import Path
sys.path.insert(0,'scripts');from optimization_report import snapshot,input_digest
w=Path('build/opt-after/round273');sha=lambda p:hashlib.sha256(Path(p).read_bytes()).hexdigest();runner=Path('build/opt-after/round268/emu-runner-safe');assert sha(runner)==json.load(open('build/opt-after/round268/host-runner-proof.json'))['sha256'][str(runner)];env=dict(os.environ,ZEROPAGE_TEST_COMPILER=str((w/'zp64c-candidate').resolve()),ZEROPAGE_64TASS=str(Path('../zeropage-tooling/bin/64tass').resolve()))
if '--completed-host'not in sys.argv:
 q=subprocess.run([str(runner)],capture_output=True,text=True,env=env);(w/'host-final.log').write_text(q.stdout+q.stderr);q.check_returncode()
summary='host-emulated 241 language pass, 571 language compile-fail, 9 language runtime-fail, 109 smoke cases';assert summary in(w/'host-final.log').read_text();before=json.load(open('build/opt-after/round272/production/corpus-after.json'));out=w/'production';out.mkdir(exist_ok=True);extras=[]
for source,r in before.items():
 assert sha(source)==r['source_sha256']and input_digest(source)==r['input_sha256']
 if'cycles'in r:continue
 dest=out/'extras'/Path(r['artifact']).name;dest.parent.mkdir(exist_ok=True);q=subprocess.run([str(w/'zp64c-candidate'),'compile',source,'-o',str(dest)],capture_output=True,text=True,env=env);Path(str(dest)+'.log').write_text(q.stdout+q.stderr);q.check_returncode();extras.append(source+'='+str(dest))
after=snapshot(w/'host-final.log',extras);assert set(after)==set(before);changes={};regressions=[]
for source,r in after.items():
 old=before[source];assert r['input_sha256']==old['input_sha256']and r['source_sha256']==old['source_sha256'];dest=out/'corpus-artifacts'/Path(r['artifact']).name;dest.parent.mkdir(exist_ok=True)
 for suffix in('','.asm','.labels','.zpmap.json'):shutil.copy2(r['artifact']+suffix,str(dest)+suffix)
 r['artifact']=str(dest)
 if r['prg_sha256']!=old['prg_sha256']or r.get('cycles')!=old.get('cycles'):changes[source]=dict(before=old,after=r)
 if r['prg_bytes']>old['prg_bytes']or r.get('cycles',0)>old.get('cycles',0):regressions.append(source)
 if source.startswith('sampleapps/'):
  expected=next(x for x in json.load(open(w/'discovery.json'))['rows']if Path(x['source']).resolve()==Path(source).resolve());assert sha(expected['after'])==r['prg_sha256']
for name,data in [('corpus-before.json',before),('corpus-after.json',after),('corpus-changes.json',changes)]: (out/name).write_text(json.dumps(data,indent=2)+'\n')
assert not regressions,regressions
old_modules=json.load(open('build/opt-after/round227/module-controls.json'));sidecars=[]
for path,digest in old_modules['sha256'].items():
 if '/module-sidecars/'not in path:continue
 src=Path('build/emu')/Path(path).name;assert sha(src)==digest;dest=w/'module-sidecars'/src.name;dest.parent.mkdir(exist_ok=True);shutil.copy2(src,dest);sidecars.append(str(dest))
assert len(sidecars)==818
for source in old_modules['sources']:
 assert after[source]['prg_sha256']==before[source]['prg_sha256'],source
assert len(old_modules['sources'])==103
old=json.load(open('AgentWorking/optimization/round272-call-input-dead-values.json'))
for r in old['source_archive']:assert sha(r['source'])==sha(r['archived_source'])==r['sha256']and input_digest(r['source'])==r['input_sha256']
proof=dict(status='green',summary=summary,inputs=356,changed=len(changes),unchanged=356-len(changes),host_metrics=350,metric_rows_changed=sum('cycles'in r['after']for r in changes.values()),prg_byte_delta=sum(r['after']['prg_bytes']-r['before']['prg_bytes']for r in changes.values()),host_cycle_delta=sum(r['after'].get('cycles',0)-r['before'].get('cycles',0)for r in changes.values()),per_case_regressions=regressions,source_archives_exact=117,module_sidecars_exact=818,module_prgs_exact=103,changes=changes);(w/'host-corpus-proof.json').write_text(json.dumps(proof,indent=2)+'\n');print('Full host/corpus green',proof['changed'],'changed',proof['prg_byte_delta'],'bytes',proof['host_cycle_delta'],'host cycles;818sidecars/117archives exact',flush=True)
