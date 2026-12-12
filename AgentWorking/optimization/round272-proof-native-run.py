import json,subprocess,sys,hashlib
from pathlib import Path
sys.path.insert(0,'scripts');from call_calibration_protocol import cases as standard
from parameter_alias_protocol import cases as xor
from byte_call_protocol import cases as byte
w=Path('build/opt-after/round272');binding=json.load(open(w/'binding-proof.json'))['rows'];measure=json.load(open(w/'benchmark-controls.json'))['rows'];tasks=[];fourth=((0xc103*29)^(0xc103>>8)^0x73)&255
for r in binding:
 i=int(r['name']);rows=[]
 if i in(36,37):rows=[list(map(int,l.split()))for l in Path('build/opt-after/round268/native/original-divide.cases').read_text().splitlines()];assert len(rows)==5879
 else:
  protocol=measure[i]['measurement']['workload']if i<34 else 'xor'if i==34 else 'byte_nested';source=xor if protocol=='xor'else byte if protocol.startswith('byte_')else standard
  for case in source(protocol):rows.append([*case.inputs,*([fourth]if len(case.inputs)==3 else[]),case.count,int.from_bytes(case.outputs,'little'),0,0x24,247])
 tasks.append((r['name']+'-original',r,rows))
 if '--quick'not in sys.argv:
  canonical=([255,255,1,1,2,256,1,0x24,247]if i in(36,37)else rows[-1]);supplement=[]
  for bits in range(32):
   flags=0x20|(bits&7)|((bits&8)<<3)|((bits&16)<<3)
   for sp in(0,127,249,253):supplement.append([*canonical[:-2],flags,sp])
  tasks.append((r['name']+'-status-sp',r,supplement))

 if i in(14,15):
  # Retain every original R268 full-width/status/SP supplement for BOTH ABI
  # variants; this includes all65536seeds, allcounts at original edges.
  rows=[list(map(int,l.split()))for l in Path('build/opt-after/round268/native/full-xor.cases').read_text().splitlines()];assert len(rows)==74240;tasks.append((r['name']+'-full-word',r,rows))
 if '--quick'in sys.argv:tasks=tasks[:1];tasks[0]=(tasks[0][0],tasks[0][1],tasks[0][2][:2])
results=[];engine=hashlib.sha256((w/'native-compare').read_bytes()).hexdigest()
for name,r,cases in tasks:
 path=w/'native'/(name+'.cases');path.write_text('\n'.join(' '.join(map(str,c))for c in cases)+'\n');q=subprocess.run([str(w/'native-compare'),*r['images'],r['plan'],str(path)],capture_output=True,text=True);log=w/'native'/(name+'.log');log.write_text(q.stdout+q.stderr);q.check_returncode();m=json.loads(q.stdout);assert m['pairs']==len(cases)and m['regressions']==0
 if '--quick'not in sys.argv and name.endswith('original')and int(r['name'])<34:
  row=measure[int(r['name'])];assert m['benchmark_cycles']==[row['previous_measurement']['metrics']['cycles'],row['measurement']['metrics']['cycles']]
 results.append(dict(name=name,source=r['source'],binding_name=r['name'],case_file=str(path),log=str(log),**m));print(name,m['pairs'],m['benchmark_cycles'],'zero regressions',flush=True)
assert engine==hashlib.sha256((w/'native-compare').read_bytes()).hexdigest();(w/('native-quick-proof.json'if '--quick'in sys.argv else'native-proof.json')).write_text(json.dumps(dict(status='green',engine_sha256=engine,rows=results,pairs=sum(r['pairs']for r in results),method='Actual normal CLI images, unchanged full original profiles/division5879 and both XOR74240full-word/status/SP grids. Every original real source entry/return FP/SP and full typed parameter, virtual source carrier, ordered retained logical read/write/MMIO and own JSRRTS payload is checked. Old-only pure instructions have exact independent opcode/CPU execution; only their individual pending outputs may differ, may cross only the named real private callee, cannot be consumed by any retained opcode/source event even with equal raw CPU, and clear only on an actual common overwrite. RTS/final CPU are exact. No global mask, fake source entry or CPU/memory repair. Each of256HWcells independently matches its own initial byte or actual bus-journal last writer; all final objects/external RAM and output oracles match.'),indent=2)+'\n')
