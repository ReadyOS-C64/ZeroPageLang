import os,shutil,subprocess
from pathlib import Path
w=Path("build/opt-after/round201")
try:
 q=subprocess.run(["../zeropage-tooling/bin/zig","build","--sysroot","/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk","--libc",str(Path("build/opt-after/round137/libc-sdk26.txt").resolve()),"--summary","all"],env=dict(os.environ,DEVELOPER_DIR="/Library/Developer/CommandLineTools",SDKROOT="/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk"),capture_output=True,text=True);(w/"cli.log").write_text(q.stdout+q.stderr);q.check_returncode();shutil.copy2("zig-out/bin/zp64c",w/"zp64c-after")
finally:shutil.copy2(w/"zp64c-before","zig-out/bin/zp64c")
