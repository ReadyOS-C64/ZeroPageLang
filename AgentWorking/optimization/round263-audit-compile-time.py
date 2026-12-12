"""Separate host compiler cost from emulated target performance."""
import json,os,subprocess,sys,time,statistics
from pathlib import Path
sys.path.insert(0,'scripts');from run_call_calibration import sha
w=Path('build/opt-after/round263');compiler_hashes={p:sha(w/('zp64c-'+p))for p in('before','after')};folder=w/'compile-time';folder.mkdir(exist_ok=True);rows=[]
for name,source in [('original','sampleapps/tictactoe/tictactoe.zp64'),('idiomatic','sampleapps/tictactoe/tictactoe_idiomatic.zp64'),('pure_switch','tests/fixtures/emu/lang/pass/parity/arrays_for_switch/switch_scalars.zp64')]:
 samples={'before':[],'after':[]}
 for repeat in range(5):
  for phase in (('before','after')if repeat%2==0 else('after','before')):
   dest=folder/(name+'-'+phase+'.prg');start=time.perf_counter();q=subprocess.run([str(w/('zp64c-'+phase)),'compile',source,'-o',str(dest)],capture_output=True,text=True,env=dict(os.environ,ZEROPAGE_64TASS=str(Path('../zeropage-tooling/bin/64tass').resolve())));elapsed=time.perf_counter()-start;q.check_returncode();reference=(w/'applications'/('tictactoe_'+name+'-'+phase+'.prg'))if name!='pure_switch'else Path(json.load(open(w/'production'/('corpus-'+phase+'.json')))[source]['artifact']);assert dest.read_bytes()==reference.read_bytes();samples[phase].append(elapsed)
 assert all(sha(w/('zp64c-'+p))==h for p,h in compiler_hashes.items());rows.append(dict(name=name,source=source,source_sha256=sha(source),wall_seconds=samples,median_seconds={p:statistics.median(v)for p,v in samples.items()}));print(name,rows[-1]['median_seconds'],flush=True)
(w/'compile-time.json').write_text(json.dumps(dict(status='green',compiler_sha256=compiler_hashes,rows=rows,method='Five alternating before/after normal CLI compile+64tass calls/app, each PRG exact accepted image. Host wall seconds include process/assembler work and local noise; separate from target cycles, no target performance claim.'),indent=2)+'\n')
