import json,os,subprocess,sys
from pathlib import Path
if not __debug__:raise SystemExit('Verification requires assertions')
sys.path.insert(0,'scripts')
from optimization_report import digest
w=Path('build/opt-after/round196');original=json.loads(Path('build/opt-after/round195/controls-after-builds.json').read_text());env=dict(os.environ,ZEROPAGE_64TASS=str(Path('../zeropage-tooling/bin/64tass').resolve()))
for phase in('before','after'):
 rows=[]
 for r in original:
  s=Path(r['source']);assert digest(s)==r['source_sha256'];p=w/('controls-'+phase)/r['compiler']/(r['workload']+'.prg');p.parent.mkdir(parents=True,exist_ok=True);compiler=w/('zp64c-'+phase);command=[str(compiler),'compile',str(s),'-o',str(p)];q=subprocess.run(command,env=env,capture_output=True,text=True);assert q.returncode==0,q.stderr
  if phase=='before':assert digest(p)==r['files']['workload.prg']
  rows.append(dict(r,compiler_sha256=digest(compiler),artifact=str(p.resolve()),command=command,files={'workload.prg':digest(p)}))
 manifest=w/('controls-'+phase+'-builds.json');manifest.write_text(json.dumps(rows,indent=2)+'\n')
subprocess.run([sys.executable,'scripts/call_calibration_measure.py',str(w/'controls-after-builds.json'),str(w/'controls-measurements.json'),'--library','build/opt-after/round151/calibration-peddle-built.dylib'],check=True)
