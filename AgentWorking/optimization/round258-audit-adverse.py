"""Actual retained-opcode and own-return faults must fail the native checker."""
import json,subprocess,re,sys
from pathlib import Path
sys.path.insert(0,'scripts');from run_call_calibration import sha
w=Path('build/opt-after/round258');proof=json.load(open(w/'focused-proof.json'));r=next(r for r in proof['rows']if Path(r['source']).stem=='03_functions');a,b=[Path(r[k])for k in('before','after')];body=b.read_bytes();load=body[0]|body[1]<<8;labels={name:int(value,16)for value,name in re.findall(r'(?m)^al ([0-9a-fA-F]+) \.(\S+)$',Path(str(b)+'.labels').read_text())};entry=labels['isEqual8'];code=next(s for s in json.load(open(str(b)+'.zpmap.json'))['sections']if s['owner']=='function:isEqual8'and s['kind']=='code');sites={opcode:next(at for at in range(entry,code['end'])if body[at-load+2]==opcode)for opcode in(0xcd,0x60)};rows=[]
for name,opcode,replacement in [('carry',0xcd,0x2c),('return',0x60,0x00)]:
 fault=w/('fault-'+name+'.prg');data=bytearray(body);data[sites[opcode]-load+2]=replacement;fault.write_bytes(data);q=subprocess.run([str(w/'focused'),str(a),str(fault),str(w/'03_functions.plan')],capture_output=True,text=True);log=w/('fault-'+name+'.log');log.write_text(q.stdout+q.stderr);assert q.returncode==6,(name,q.returncode);
 if name=='carry':
  cpu=re.search(r'cpu=([0-9a-f]+)/([0-9a-f]+)',q.stderr);assert cpu and int(cpu[1],16)^int(cpu[2],16)==1<<24
 rows.append(dict(name=name,writer_or_opcode_pc=sites[opcode],old_opcode=opcode,new_opcode=replacement,artifact=str(fault),return_code=q.returncode,log=str(log)))
files=[Path(__file__),*[Path(r[k])for r in rows for k in('artifact','log')]];(w/'adverse.json').write_text(json.dumps(dict(status='green',rows=rows,method='Each independently altered actual retained opcode is rejected by the same unmodified exact raw CPU/real JSR/RTS/write checker. No trace expectation refresh or failing-positive downgrade.',sha256={str(p):sha(p)for p in files}),indent=2)+'\n');print('Two actual native carry/own-return faults rejected',flush=True)
