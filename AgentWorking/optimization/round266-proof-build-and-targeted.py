import concurrent.futures,json,os,subprocess,time,hashlib
from pathlib import Path
w=Path('build/opt-after/round266')
def sha(p):return hashlib.sha256(Path(p).read_bytes()).hexdigest()
sources={str(p):sha(p)for p in sorted(Path('src').rglob('*'))if p.is_file()and p.suffix in('.zig','.asm')};env=dict(os.environ,DEVELOPER_DIR='/Library/Developer/CommandLineTools')
base=['../zeropage-tooling/bin/zig'];options=['--sysroot','/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk','--libc','build/opt-after/round137/libc-sdk26.txt']
commands=[('unit-targeted',base+['test','src/root.zig','--test-filter','loop argument hoisting','-O','Debug',*options]),('compiler',base+['build-exe','src/main.zig','-O','ReleaseSafe',*options,'-femit-bin='+str(w/'zp64c-candidate')])]
def run(row):
 name,cmd=row;start=time.perf_counter();p=subprocess.run(cmd,capture_output=True,text=True,env=env);(w/(name+'.log')).write_text(p.stdout+p.stderr);assert all(sha(p)==h for p,h in sources.items());p.check_returncode();print(name,'green',flush=True);return dict(name=name,command=cmd,seconds=time.perf_counter()-start,exit_code=p.returncode)
with concurrent.futures.ThreadPoolExecutor(max_workers=2)as pool:results=list(pool.map(run,commands))
(w/'initial-build-proof.json').write_text(json.dumps(dict(status='green',rows=results,compiler_sha256=sha(w/'zp64c-candidate'),production_sha256=sources),indent=2)+'\n')
