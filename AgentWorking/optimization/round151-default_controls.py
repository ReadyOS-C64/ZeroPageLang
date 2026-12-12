import json,os,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts')
from run_call_calibration import sha
root=Path.cwd();work=root/'build/opt-after/round151';base=work/'calls-portable';rows=json.loads((base/'all-builds.json').read_text());controls=[];env=dict(os.environ,ZEROPAGE_64TASS=str((root/'../zeropage-tooling/bin/64tass').resolve()))
for original in rows:
 if not original['compiler'].startswith('zeropage-'):continue
 variant=original['compiler'].removeprefix('zeropage-');label='zeropage-default-'+variant;source=Path(original['source']);text=source.read_text();needle='fn benchmark() callconv(.static) void';assert text.count(needle)==1
 folder=work/'controls'/label/original['workload'];folder.mkdir(parents=True,exist_ok=True);s=folder/'workload.zp64';s.write_text(text.replace(needle,'fn benchmark() void'));p=folder/'workload.prg';command=[str(base/'zp64c-frozen'),'compile',str(s),'-o',str(p)];r=subprocess.run(command,env=env,capture_output=True,text=True);(folder/'compile.log').write_text(r.stdout+r.stderr);assert r.returncode==0,r.stderr
 controls.append(dict(original,compiler=label,source=str(s),source_sha256=sha(s),artifact=str(p),command=command,files={'workload.prg':sha(p)},source_change='Only benchmark callconv(.static) is omitted; unannotated benchmark remains static and its actual timing label must survive. Kernel conventions and machine declarations are unchanged.'))
manifest=work/'control-builds.json';manifest.write_text(json.dumps(controls,indent=2)+'\n')
subprocess.run([sys.executable,'scripts/call_calibration_measure.py',str(manifest),str(work/'control-measurements.json'),'--library',str(work/'calibration-peddle-built.dylib')],check=True)
