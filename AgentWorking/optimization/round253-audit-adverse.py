from pathlib import Path
import json,subprocess,sys
sys.path.insert(0,'scripts');from run_call_calibration import sha
from call_calibration_measure import labels
w=Path('build/opt-after/round253');d=w/'adverse';d.mkdir(exist_ok=True);r=json.loads((w/'emission-proof.json').read_text())['rows'][0];raw=Path(r['after']).read_bytes();text=Path(r['after']+'.asm').read_text();rows=[]
# Byte-free annotation proves the actual TXA and first real mix RTS locations.
lines=[];owner=None;txa=0;ret=0
for line in text.splitlines():
 m=__import__('re').match(r'; zeropage_section_begin owner=function:(\w+) kind=code',line)
 if m:owner=m[1]
 if owner=='workload_update'and line.strip()=='txa':lines.append('r253_fault_txa_'+str(txa)+':');txa+=1
 if owner=='workload_mix'and line.strip()=='rts'and ret==0:lines.append('r253_fault_return:');ret+=1
 lines.append(line)
 if line.startswith('; zeropage_section_end '):owner=None
src=d/'marked.asm';src.write_text('\n'.join(lines)+'\n');prg=d/'marked.prg';q=subprocess.run(['../zeropage-tooling/bin/64tass','--m65xx','--cbm-prg','--vice-labels','-l',str(prg)+'.labels','-o',str(prg),str(src)],capture_output=True,text=True);(d/'marked.log').write_text(q.stdout+q.stderr);q.check_returncode();assert prg.read_bytes()==raw;lab=labels(Path(str(prg)+'.labels'));origin=int.from_bytes(raw[:2],'little');off=lambda p:p-origin+2
# Identify the forwarded high store from its actual machine bytes, not an
# arbitrary TXA in the arithmetic prologue.
forward=next(lab['r253_fault_txa_'+str(i)]for i in range(txa)if raw[off(lab['r253_fault_txa_'+str(i)]):off(lab['r253_fault_txa_'+str(i)])+4]==b'\x8a\x8d\x0e\xc8')
for name in ('wrong-source-register','live-return-carry'):
 data=bytearray(raw)
 if name=='wrong-source-register':data[off(forward)]=0x98
 else:
  at=off(lab['r253_fault_return']);assert data[at:at+2]==b'\x60\x60';data[at]=0x38
 image=d/(name+'.prg');image.write_bytes(data);cases=d/(name+'.cases');cases.write_bytes((w/'native-proof'/(r['name']+'.cases')).read_bytes());args=[str(w/'native'),r['before'],str(image),str(w/'native-proof'/(r['name']+'.plan')),str(cases)];q=subprocess.run(args,capture_output=True,text=True);log=d/(name+'.log');log.write_text(q.stdout+q.stderr);assert q.returncode==5 and'trace='in q.stderr,(name,q.stderr)
 if name=='live-return-carry':assert 'out=1'in q.stderr and'ordinary=1 hardware=1'in q.stderr
 rows.append(dict(name=name,return_code=q.returncode,diagnostic=q.stderr,image=str(image),log=str(log)));print(name,'correctly rejected',q.stderr.strip(),flush=True)
files=[Path(__file__),src,prg,Path(str(prg)+'.labels'),d/'marked.log',*[Path(r[k])for r in rows for k in ('image','log')]];(w/'adverse-proof.json').write_text(json.dumps(dict(status='green',rows=rows,method='Real current PRG fault images with actual byte-bound TXA/RTS sites. Wrong source transfer rejects full typed/calling result. SEC before real RTS preserves ordered ordinary/HW writes and final output, but source return raw carry trace rejects. Original checker, source inputs and production guards unchanged. Fault runs excluded from normal performance totals.',sha256={str(p):sha(p)for p in files}),indent=2)+'\n')
