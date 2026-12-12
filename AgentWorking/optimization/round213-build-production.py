import os,shutil,subprocess
from pathlib import Path
w=Path('build/opt-after/round213');installed=Path('zig-out/bin/zp64c');assert installed.read_bytes()==(w/'zp64c-before').read_bytes()
try:
 q=subprocess.run(['../zeropage-tooling/bin/zig','build','--sysroot','/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk','--libc',str(Path('build/opt-after/round137/libc-sdk26.txt').resolve()),'--summary','all'],capture_output=True,text=True,env=dict(os.environ,DEVELOPER_DIR='/Library/Developer/CommandLineTools'));(w/'cli.log').write_text(q.stdout+q.stderr);q.check_returncode();shutil.copy2(installed,w/'zp64c-built');os.replace(w/'zp64c-built',w/'zp64c-after')
finally:shutil.copy2(w/'zp64c-before',installed)
