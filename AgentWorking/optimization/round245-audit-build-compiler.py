"""Build the identical compiler source in Debug and ReleaseSafe; retain safety checks."""
import json,os,subprocess,sys,time
from pathlib import Path
sys.path.insert(0,'scripts');from run_call_calibration import sha
w=Path('build/opt-after/round245');sources=sorted(p for p in Path('src').rglob('*')if p.is_file()and p.suffix in('.zig','.asm'));hashes={str(p):sha(p)for p in sources}
for mode in ('Debug','ReleaseSafe'):
 dest=w/('zp64c-debug'if mode=='Debug'else'zp64c-after');candidate=w/('zp64c-candidate-'+mode);command=['../zeropage-tooling/bin/zig','build-exe','src/main.zig','-O',mode,'--sysroot','/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk','--libc',str(Path('build/opt-after/round137/libc-sdk26.txt').resolve()),'-femit-bin='+str(candidate)];start=time.perf_counter();q=subprocess.run(command,capture_output=True,text=True,env=dict(os.environ,DEVELOPER_DIR='/Library/Developer/CommandLineTools'));elapsed=time.perf_counter()-start;log=w/('build-'+mode+'.log');log.write_text(q.stdout+q.stderr);q.check_returncode();assert all(sha(p)==h for p,h in hashes.items());candidate.replace(dest)
 evidence=w/('compiler-debug-build-evidence.json'if mode=='Debug'else'compiler-build-evidence.json');evidence.write_text(json.dumps(dict(status='green',command=command,host_build_mode=mode,runtime_safety_checks=True,build_elapsed_seconds=elapsed,binary_sha256=sha(dest),sha256=hashes),indent=2)+'\n');print(mode,'normal CLI built and source-bound',sha(dest),'build seconds',elapsed,flush=True)
