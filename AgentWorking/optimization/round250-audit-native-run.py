"""Execute R250 unchanged full-source checker on exact before/after normal application PRGs, empty ignored-RAM set."""
import json,subprocess,sys
from pathlib import Path
w=Path('build/opt-after/round250');name=sys.argv[1];assert name in('original','idiomatic')
for mode in('renderer','startup','keys','kernels'):
 q=subprocess.run([str(w/'native'),str(w/'applications'/('tictactoe_'+name+'-before.prg')),str(w/'applications'/('tictactoe_'+name+'-after.prg')),str(w/('native-'+name+'.plan')),mode,str(w/('native-'+name+'-'+mode+'.jsonl'))],capture_output=True,text=True);(w/('native-'+name+'-'+mode+'.log')).write_text(q.stdout+q.stderr);q.check_returncode();r=json.loads(q.stdout);assert r['status']=='green';print(name,mode,r,flush=True)
