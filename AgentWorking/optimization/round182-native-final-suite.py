import concurrent.futures,subprocess,sys
from pathlib import Path
n=Path(__file__).parent
def execute(name):
 with (n/(name+'-final.log')).open('w')as log:
  result=subprocess.run([sys.executable,str(n/(name+'.py'))],stdout=log,stderr=subprocess.STDOUT)
 assert result.returncode==0,(name,result.returncode)
 return name
# Inventory modules now use unique per-output/phase temporary paths. The first
# six families have distinct sources/artifacts and no dependency on each other.
# Actual-main needs the original word/local images, so it runs after those jobs.
names=('run','placements','words','locals','contexts','overflow')
with concurrent.futures.ThreadPoolExecutor(max_workers=4)as pool:
 jobs={name:pool.submit(execute,name)for name in names}
 for name in names:
  assert jobs[name].result()==name
  print(name,'passed',flush=True)
execute('main-contexts');print('main-contexts passed',flush=True)
