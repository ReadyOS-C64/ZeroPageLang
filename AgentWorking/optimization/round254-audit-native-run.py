import subprocess,sys,json
from pathlib import Path
w=Path('build/opt-after/round254');name=sys.argv[1]
for mode in ('renderer','startup','keys','kernels'):
 args=[str(w/'native'),*[str(w/'applications'/('tictactoe_'+name+'-'+p+'.prg'))for p in ('before','after')],str(w/('native-'+name+'.plan')),mode,str(w/('native-'+name+'-'+mode+'.jsonl'))]
 q=subprocess.run(args,capture_output=True,text=True);(w/('native-'+name+'-'+mode+'.log')).write_text(q.stdout);(w/('native-'+name+'-'+mode+'-diagnostics.log')).write_text(q.stderr);q.check_returncode();r=json.loads(q.stdout);assert r['status']=='green';print(name,mode,r['cycles'],r['regressions'],r['hardware_peak'],q.stderr.strip(),flush=True)
