import json,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from run_call_calibration import sha
from call_calibration_measure import labels
w=Path('build/opt-after/round252');d=w/'adverse';d.mkdir(exist_ok=True);row=json.loads((w/'binding-proof.json').read_text())['rows'][0];old=w/'applications/tictactoe_original-before.prg';current=w/'applications/tictactoe_original-after.prg';raw=current.read_bytes();origin=int.from_bytes(raw[:2],'little');off=lambda pc:pc-origin+2
end=labels(w/'original-old-pixel-instructions.prg.labels')['r252_pixel_end']-6;assert raw[off(end-2):off(end+1)]==b'\x60\x60\x00';rows=[]
for name in ('wrong-forward-destination','return-carry','extra-balanced-PHA-PLA'):
 patched=bytearray(raw)
 if name=='wrong-forward-destination':
  site=row['pairs'][0];at=off(site['after_store']);assert patched[at]==0x8d;patched[at+1:at+3]=(site['target']+1).to_bytes(2,'little')
 elif name=='return-carry':patched[off(end-2)]=0x38
 else:patched[off(end-2):off(end+1)]=b'\x48\x68\x60'
 image=d/(name+'.prg');image.write_bytes(patched);args=[str(w/'native'),str(old),str(image),str(w/'native-original.plan'),'kernels',str(d/(name+'.jsonl'))];q=subprocess.run(args,capture_output=True,text=True);log=d/(name+'.log');log.write_text(q.stdout+q.stderr);assert q.returncode==5 and 'failure mode=kernels'in q.stderr,(name,q.returncode,q.stderr)
 if name=='return-carry':assert 'CPU=0 ABI=0'in q.stderr and'writes=1'in q.stderr and'finalData=1'in q.stderr
 if name=='extra-balanced-PHA-PLA':assert 'CPU=1 ABI=1'in q.stderr and'writes=0'in q.stderr and'finalData=1'in q.stderr
 rows.append(dict(name=name,return_code=q.returncode,diagnostic=q.stderr,image=str(image),log=str(log)));print(name,'correctly rejected',q.stderr.strip(),flush=True)
files=[Path(__file__),w/'native',w/'binding-proof.json',*[Path(r[k])for r in rows for k in('image','log')]];(w/'adverse-proof.json').write_text(json.dumps(dict(status='green',rows=rows,method='Altered actual new PRGs only, original Peddle checker unchanged. Wrong moved-STA destination rejects ordinary memory/value relation. SEC before real RTS leaves final ordinary data/writes unchanged but rejects actual full CPU/source return flags. Extra real PHA/PLA/RTS preserves final ordinary data/raw CPU/source ABI but fails ordered raw hardware-write journal. Fault executions excluded from normal timing/coverage totals.',sha256={str(p):sha(p)for p in files}),indent=2)+'\n')
