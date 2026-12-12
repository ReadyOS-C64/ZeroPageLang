import json,os,shutil,subprocess,sys
from pathlib import Path
if not __debug__:raise SystemExit('Verification requires assertions')
sys.path.insert(0,'scripts')
from optimization_report import digest
root=Path.cwd();w=root/'build/opt-after/round187';c=w/'calibration';c.mkdir(exist_ok=True);prior=root/'build/opt-after/round186/calibration';original=root/'build/compiler-calibration-agent';rows=[];inputs=[];env=dict(os.environ,ZEROPAGE_64TASS=str((root/'../zeropage-tooling/bin/64tass').resolve()))
for name in('measure.py','protocol.py'):shutil.copy2(prior/name,c/name)
shutil.copy2(root/'build/opt-after/round151/calibration-peddle-built.dylib',c/'calibration-peddle.dylib')
old=[r for r in json.loads((prior/'builds.json').read_text())if r['compiler_sha256']==digest(w/'zp64c-before')];assert len(old)==3
for phase,label in(('before','zeropage-r186'),('after','zeropage-r187')):
 for r in old:
  source=original/'sources'/r['workload']/'workload.zp64';assert digest(source)==r['source_sha256'];inputs.append(source);folder=c/'artifacts'/label/r['workload'];folder.mkdir(parents=True,exist_ok=True);p=folder/'workload.prg';compiler=w/('zp64c-'+phase);command=[str(compiler),'compile',str(source),'-o',str(p)];q=subprocess.run(command,env=env,capture_output=True,text=True);assert q.returncode==0,q.stderr
  if phase=='before':assert digest(p)==r['files']['workload.prg']
  rows.append(dict(compiler=label,compiler_sha256=digest(compiler),workload=r['workload'],source=str(source),source_sha256=digest(source),command=command,artifact=str(p),files={'workload.prg':digest(p)}))
(c/'builds.json').write_text(json.dumps(rows,indent=2)+'\n');subprocess.run([sys.executable,str(c/'measure.py'),str(c/'builds.json'),str(c/'measurements.json')],check=True);data=json.loads((c/'measurements.json').read_text());assert data['status']=='green'and len(data['rows'])==6 and sum(r['cases']for r in data['rows'])==626
(c/'proof.json').write_text(json.dumps(dict(status='green',cases=626,method='The three frozen original calibration sources are freshly compiled with actual R186/R187 compilers. Before images reproduce R186 byte-for-byte. Only internal pairs are measured; no competitors are rebuilt or re-ranked. Shared repo-owned R151 native runner previously reproduces the complete old calibration.',sha256={str(p):digest(p)for p in[Path(__file__),w/'zp64c-before',w/'zp64c-after',c/'measure.py',c/'protocol.py',c/'calibration-peddle.dylib',c/'builds.json',c/'measurements.json',*sorted(set(inputs))]}),indent=2)+'\n')
