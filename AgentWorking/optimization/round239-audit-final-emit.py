"""Bind prior fast emulator measurements to exact settled-compiler target bytes."""
import json,os,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from run_call_calibration import sha
from call_calibration_measure import labels
w=Path('build/opt-after/round239');final=json.load(open(w/'compiler-build-evidence.json'));development=json.load(open(w/'compiler-development-evidence.json'));assert final['status']=='green'and sha(w/'zp64c-after')==final['binary_sha256'];difference=[p for p,h in final['sha256'].items()if development['sha256'].get(p)!=h];assert difference==['src/affine_reduction_tests.zig','src/codegen/tass64/backend_tests.zig']
for p,h in final['sha256'].items():assert sha(p)==h,p
tasks=[]
for source,r in json.load(open(w/'production/corpus-after.json')).items():tasks.append((source,r['artifact']))
for r in json.load(open(w/'after/measurements.json'))['rows']:tasks.append((r['source'],r['artifact']))
for r in json.load(open(w/'benchmark-builds.json'))['rows']:tasks.append((r['source'],r['phases']['after']['artifact']))
assert len(tasks)==390
rows=[];files=[Path(__file__),w/'compiler-build-evidence.json',w/'compiler-development-evidence.json',w/'zp64c-after']
for i,(source,reference)in enumerate(tasks):
 folder=w/'final-emissions'/str(i);folder.mkdir(parents=True,exist_ok=True);target=folder/Path(reference).name;args=[]
 for module in sorted(Path('build/emu').glob(Path(reference).name+'.*.module.prg.zpmod.json')):
  ident=json.load(open(module))['module_id'];reloc=Path(str(module).removesuffix('.json')+'.relocsim.json');assert reloc.is_file();args.extend(['--dependency-module',ident+'='+str(module),'--dependency-relocsim',ident+'='+str(reloc)]);files.extend([module,reloc])
 q=subprocess.run([str(w/'zp64c-after'),'compile',source,'-o',str(target),*args],capture_output=True,text=True,env=dict(os.environ,ZEROPAGE_64TASS=str(Path('../zeropage-tooling/bin/64tass').resolve())));log=folder/'compile.log';log.write_text(q.stdout+q.stderr);q.check_returncode();assert target.read_bytes()==Path(reference).read_bytes(),source
 assert labels(Path(str(target)+'.labels'))==labels(Path(reference+'.labels')),source
 maps=[json.load(open(str(p)+'.zpmap.json'))for p in(reference,target)]
 for m in maps:m['prg'].pop('path')
 assert maps[0]==maps[1],source
 rows.append(dict(source=source,source_sha256=sha(source),reference=reference,final_artifact=str(target),prg_sha256=sha(target)));files.extend([log,*[Path(str(target)+s)for s in('','.asm','.labels','.zpmap.json')]])
 if i%75==0:print('settled CLI byte-identical emission',i+1,'of390',flush=True)
(w/'final-emission-proof.json').write_text(json.dumps(dict(status='green',final_compiler_sha256=final['binary_sha256'],development_compiler_sha256=development['binary_sha256'],only_source_difference=difference,exact_prgs_labels_and_normalized_maps=390,rows=rows,method='The only development-to-final compiler source difference is two historical Zig test checkpoint/ordered-SP-FP assertions/comments, with no normal compiler implementation change. All356 corpus/30profile/four paired benchmark sources re-emitted by actual settled normal CLI: every PRG byte, label address and path-normalized map exact to fast measured images. Those Peddle/host results apply to these exact final target bytes without repeating executions. Original development measurement/compiler hashes stay intact, not relabelled as fresh final runs. Complete-app native/interactive proofs separately use the final compiler emissions.',sha256={str(p):sha(p)for p in files}),indent=2)+'\n');print('390 final normal CLI target images exact; original fast execution evidence retained',flush=True)
