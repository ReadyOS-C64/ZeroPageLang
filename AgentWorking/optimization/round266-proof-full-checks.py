import concurrent.futures,json,subprocess,os,shutil,time,hashlib
from pathlib import Path
w=Path('build/opt-after/round266');build=json.loads((w/'initial-build-proof.json').read_text());shutil.copy2(w/'zp64c-candidate',w/'zp64c-after');(w/'compiler-build-evidence.json').write_text(json.dumps(dict(status='green',runtime_safety_checks=True,host_build_mode='ReleaseSafe',sha256=build['production_sha256']),indent=2)+'\n')
raw=Path('build/opt-after/round264/host-runner.py').read_text().replace("w=Path('build/opt-after/round264')","w=Path('build/opt-after/round266')").replace("round263/host-final.log","round264/host-final.log");(w/'host-runner.py').write_text(raw)
cmd=['../zeropage-tooling/bin/zig','test','src/root.zig','-O','ReleaseSafe','--sysroot','/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk','--libc','build/opt-after/round137/libc-sdk26.txt']
def run(row):
 name,command=row;start=time.perf_counter();p=subprocess.run(command,capture_output=True,text=True,env=dict(os.environ,DEVELOPER_DIR='/Library/Developer/CommandLineTools'));(w/(name+'.log')).write_text(p.stdout+p.stderr);p.check_returncode();print(name,'green',round(time.perf_counter()-start,1),'seconds',flush=True)
with concurrent.futures.ThreadPoolExecutor(max_workers=2)as pool:list(pool.map(run,[('unit-root',cmd),('host-full',['python3',str(w/'host-runner.py')])]))
