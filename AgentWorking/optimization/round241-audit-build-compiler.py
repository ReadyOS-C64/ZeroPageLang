"""Build the normal CLI atomically and bind the unchanged source inputs."""
import json,os,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from run_call_calibration import sha
w=Path('build/opt-after/round241');sources=sorted(p for p in Path('src').rglob('*')if p.is_file()and p.suffix in('.zig','.asm'));hashes={str(p):sha(p)for p in sources};candidate=w/'zp64c-candidate';command=['../zeropage-tooling/bin/zig','build-exe','src/main.zig','--sysroot','/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk','--libc',str(Path('build/opt-after/round137/libc-sdk26.txt').resolve()),'-femit-bin='+str(candidate)]
q=subprocess.run(command,capture_output=True,text=True,env=dict(os.environ,DEVELOPER_DIR='/Library/Developer/CommandLineTools'));(w/'build.log').write_text(q.stdout+q.stderr);q.check_returncode();assert all(sha(p)==h for p,h in hashes.items());candidate.replace(w/'zp64c-after');(w/'compiler-build-evidence.json').write_text(json.dumps(dict(status='green',command=command,binary_sha256=sha(w/'zp64c-after'),sha256=hashes),indent=2)+'\n');print('normal CLI built and source-bound',sha(w/'zp64c-after'))
