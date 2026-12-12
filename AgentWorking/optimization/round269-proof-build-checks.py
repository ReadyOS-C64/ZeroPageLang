import json,hashlib,os,subprocess,time,concurrent.futures
from pathlib import Path
w=Path('build/opt-after/round269');sha=lambda p:hashlib.sha256(Path(p).read_bytes()).hexdigest();sources={str(p):sha(p)for p in sorted(Path('src').rglob('*'))if p.is_file()and p.suffix in('.zig','.asm')};options=['--sysroot','/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk','--libc','build/opt-after/round137/libc-sdk26.txt'];zig='../zeropage-tooling/bin/zig'
def run(row):
 name,cmd=row;start=time.perf_counter();p=subprocess.run(cmd,capture_output=True,text=True,env=dict(os.environ,DEVELOPER_DIR='/Library/Developer/CommandLineTools'));(w/(name+'.log')).write_text(p.stdout+p.stderr);p.check_returncode();assert all(sha(p)==h for p,h in sources.items());print(name,'green',round(time.perf_counter()-start,2),flush=True);return dict(name=name,command=cmd,seconds=time.perf_counter()-start)
with concurrent.futures.ThreadPoolExecutor(max_workers=2)as pool:rows=list(pool.map(run,[('unit-root',[zig,'test','src/root.zig','-O','ReleaseSafe',*options]),('compiler',[zig,'build-exe','src/main.zig','-O','ReleaseSafe',*options,'-femit-bin='+str(w/'zp64c-candidate')])]))
(w/'build-proof.json').write_text(json.dumps(dict(status='green',rows=rows,production_sha256=sources,compiler_sha256=sha(w/'zp64c-candidate'),mode='ReleaseSafe',runtime_safety_checks=True),indent=2)+'\n')
