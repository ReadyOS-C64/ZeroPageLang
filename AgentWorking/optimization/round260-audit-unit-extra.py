import json,subprocess
from pathlib import Path
w=Path('build/opt-after/round260');cmd=json.load(open(w/'host-runner-proof.json'))['command'];cmd[1]='test';cmd=[('-femit-bin='+str(w/'emu-runner-unit'))if s.startswith('-femit-bin=')else s for s in cmd];q=subprocess.run(cmd,capture_output=True,text=True);(w/'unit-emu-runner.log').write_text(q.stdout+q.stderr);q.check_returncode();assert 'All 15 tests passed.'in q.stdout+q.stderr
for name in ('test_optimization_report.py','test_byte_call_protocol.py','test_real_call_calibration.py'):
 q=subprocess.run(['python3','-B','-m','unittest','discover','-s','scripts','-p',name],capture_output=True,text=True);(w/(name+'.log')).write_text(q.stdout+q.stderr);q.check_returncode()
print('15 emulator-runner units and all3 reporting/protocol test modules green',flush=True)
