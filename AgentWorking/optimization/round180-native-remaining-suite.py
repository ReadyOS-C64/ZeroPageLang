import subprocess,sys
from pathlib import Path
n=Path(__file__).parent
for name in ('placements','words','locals','contexts','overflow','main-contexts'):
 with (n/(name+'-final.log')).open('w')as log:
  r=subprocess.run([sys.executable,str(n/(name+'.py'))],stdout=log,stderr=subprocess.STDOUT)
 assert r.returncode==0,(name,r.returncode)
 print(name+' passed',flush=True)
