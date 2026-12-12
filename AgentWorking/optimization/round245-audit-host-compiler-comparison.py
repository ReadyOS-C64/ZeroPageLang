"""Same source/safety, target equivalence, checked host compile-time/RSS sample."""
import json,os,statistics,subprocess,sys,time,re
from pathlib import Path
sys.path.insert(0,'scripts');from run_call_calibration import sha
from optimization_report import input_digest
w=Path('build/opt-after/round245');out=w/'host-compiler-comparison';out.mkdir(exist_ok=True);builds=[json.load(open(w/f))for f in('compiler-debug-build-evidence.json','compiler-build-evidence.json')];assert builds[0]['sha256']==builds[1]['sha256']and all(b['runtime_safety_checks']for b in builds)
tasks=[dict(name=r['name'],source=r['source'],reference=r['after'])for r in json.load(open(w/'application-builds.json'))['rows']];tasks += [dict(name=r['name'],source=r['source'],reference=r['artifact'])for r in json.load(open(w/'benchmark-controls.json'))['rows']if r['name'].startswith('paired-')];assert len(tasks)==7
rows=[];files=[Path(__file__),w/'zp64c-debug',w/'zp64c-after',w/'compiler-debug-build-evidence.json',w/'compiler-build-evidence.json'];env=dict(os.environ,ZEROPAGE_64TASS=str(Path('../zeropage-tooling/bin/64tass').resolve()))
for task in tasks:
 samples={'Debug':[],'ReleaseSafe':[]};peaks={'Debug':[],'ReleaseSafe':[]}
 for iteration in range(3):
  modes=('Debug','ReleaseSafe')if iteration%2==0 else('ReleaseSafe','Debug')
  for mode in modes:
   folder=out/task['name']/(mode+'-'+str(iteration));folder.mkdir(parents=True,exist_ok=True);artifact=folder/'workload.prg';binary=w/('zp64c-debug'if mode=='Debug'else'zp64c-after');cmd=['/usr/bin/time','-l',str(binary),'compile',task['source'],'-o',str(artifact)];start=time.perf_counter();q=subprocess.run(cmd,capture_output=True,text=True,env=env);seconds=time.perf_counter()-start;log=folder/'compile.log';log.write_text(q.stdout+q.stderr);q.check_returncode();match=re.search(r'(\d+)\s+maximum resident set size',q.stderr);assert match;samples[mode].append(seconds);peaks[mode].append(int(match[1]))
   for suffix in('','.asm','.labels'):assert Path(str(artifact)+suffix).read_bytes()==Path(task['reference']+suffix).read_bytes(),(task['name'],mode,suffix)
   maps=[json.load(open(str(p)+'.zpmap.json'))for p in(artifact,task['reference'])]
   for m in maps:m['prg'].pop('path')
   assert maps[0]==maps[1];files.extend([log,*[Path(str(artifact)+s)for s in('','.asm','.labels','.zpmap.json')]])
 median={mode:statistics.median(values)for mode,values in samples.items()};rows.append(dict(task,source_sha256=sha(task['source']),input_sha256=input_digest(task['source']),compiler_debug_sha256=sha(w/'zp64c-debug'),compiler_safe_sha256=sha(w/'zp64c-after'),target_sha256=sha(task['reference']),prg_bytes=Path(task['reference']).stat().st_size,samples_seconds=samples,median_seconds=median,peak_rss_bytes=peaks,median_ratio_debug_over_safe=median['Debug']/median['ReleaseSafe'],fewer_host_compile_time_percent=100*(1-median['ReleaseSafe']/median['Debug'])));print(task['name'],median,'Debug/Safe',rows[-1]['median_ratio_debug_over_safe'],flush=True)
negative=[]
for source in sorted(Path('tests/fixtures/emu/lang/fail_compile').glob('*.zp64'))[:5]:
 results=[]
 for mode in('Debug','ReleaseSafe'):
  folder=out/'diagnostics'/source.stem/mode;folder.mkdir(parents=True,exist_ok=True);binary=w/('zp64c-debug'if mode=='Debug'else'zp64c-after');q=subprocess.run([str(binary),'compile',str(source),'-o',str(folder/'fail.prg')],capture_output=True,text=True,env=env);log=folder/'compile.log';log.write_text(q.stdout+q.stderr);assert q.returncode!=0;results.append((q.returncode,q.stdout,q.stderr));files.append(log)
 assert results[0]==results[1],source;negative.append(dict(source=str(source),source_sha256=sha(source),return_code=results[0][0],diagnostic_exact=True))
proof=dict(status='green',rows=rows,diagnostic_controls=negative,target_emissions_exact=42,source_files=len(builds[0]['sha256']),method='Same exact compiler source built Debug/ReleaseSafe with runtime safety checks. Three alternating-order end-to-end compile/assembler samples for three complete apps and all four original static/stack paired benchmarks, same source/dependency digests and exact PRG/assembly/labels/normalized full maps. Per-process Darwin /usr/bin/time -l peak RSS bytes retained. No other verification job was intentionally run during sampling. Local wall-time samples, not target C64 cycle gains or broad throughput guarantees; source build time and full-test peak RSS reported separately. Five same-input negative diagnostics exact; full571compile-fail suite separately passes checked final compiler.',sha256={str(p):sha(p)for p in files})
(w/'host-compiler-proof.json').write_text(json.dumps(proof,indent=2)+'\n');print('Same-source checked compiler comparison green;42target emissions/five diagnostics exact.',flush=True)
