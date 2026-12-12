"""Reproduce the two exact normal-image Peddle commands and freeze their proof."""
import subprocess,sys
from pathlib import Path
w=Path('build/opt-after/round234');old=w/'applications/tictactoe_idiomatic-before.prg';new=w/'applications/tictactoe_idiomatic-after.prg'
for mode,name,output in [('applications','native-applications','application-cases.jsonl'),('packets','native-packets','unused-packets.jsonl')]:
 q=subprocess.run([str(w/'native'),str(old),str(new),str(w/'native.plan'),mode,str(w/output)],capture_output=True,text=True);(w/(name+'.log')).write_text(q.stdout+q.stderr);q.check_returncode()
subprocess.run([sys.executable,str(w/'native-record.py')],check=True)
