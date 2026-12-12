import subprocess,sys
from pathlib import Path
n=Path(__file__).parent
for name in ('run','placements','words','locals','contexts','overflow','main-contexts'):
 with (n/(name+'-final.log')).open('w')as log:
  result=subprocess.run([sys.executable,str(n/(name+'.py'))],stdout=log,stderr=subprocess.STDOUT)
 assert result.returncode==0,(name,result.returncode)
 print(name,'passed',flush=True)
