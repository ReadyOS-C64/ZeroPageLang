import json,os,shutil,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from optimization_report import digest
w=Path('build/opt-after/round188');n=w/'native';cxx=os.environ.get('CXX') or (str(Path('../zeropage-tooling/bin/clang++').resolve()) if Path('../zeropage-tooling/bin/clang++').is_file() else shutil.which('clang++'));assert cxx
sources=sorted(Path('third_party/peddle/Peddle').glob('*.cpp'));env=dict(os.environ,DEVELOPER_DIR='/Library/Developer/CommandLineTools',SDKROOT='/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk')
for name,record in [('compare','build-provenance'),('compare-public','build-public-provenance')]:
 command=[cxx,'-std=c++20','-O2','-Ithird_party/peddle',str(n/(name+'.cpp')),*map(str,sources),'-o',str(n/name)];q=subprocess.run(command,env=env,capture_output=True,text=True);(n/(name+'-build.log')).write_text(q.stdout+q.stderr);q.check_returncode()
 files=[Path(__file__),n/(name+'.cpp'),n/name,Path('third_party/peddle/zeropage_peddle.cpp'),Path('third_party/peddle/zeropage_peddle.h'),*sources]
 (n/(record+'.json')).write_text(json.dumps(dict(method='R188 adds exact absolute-read points with runtime snapshot byte equality and ordered read events; unregistered reads of selected cells still reject. All other RAM, raw CPU/call, source and hardware checks retained. READS protocol generated only after independent alias binding using actual assembled addresses.',command=command,sha256={str(p):digest(p)for p in files}),indent=2)+'\n')
 print(name,'built',flush=True)
