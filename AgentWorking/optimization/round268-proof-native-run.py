import json,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from parameter_alias_protocol import cases as xor_cases,oracle as xor_oracle
w=Path('build/opt-after/round268');binding=json.load(open(w/'binding-proof.json'));tasks=[];normal=([255,255,255,((0xc103*29)^(0xc103>>8)^0x73)&255,255,xor_oracle(65535,255),0,0x24,247]);tasks.append(('quick-xor','xor',[normal]));tasks.append(('quick-divide','divide',[[255,255,1,1,2,256,1,0x24,247]]))
if '--full'in sys.argv:
 rows=[];fourth=((0xc103*29)^(0xc103>>8)^0x73)&255
 for case in xor_cases('xor'):rows.append([*case.inputs,fourth,case.count,int.from_bytes(case.outputs,'little'),0,0x24,247])
 tasks.append(('original-xor','xor',rows));rows=[];edges=(0,1,127,128,255,256,257,32767,32768,33023,33024,33025,65279,65280,65534,65535);counts=(0,1,2,3,7,15,127,254,255)
 def case(seed,count,status=None):
  i=len(rows);flags=(0x20|((seed^count)&0xc7))if status is None else status;return[seed&255,seed>>8,count,fourth,count,xor_oracle(seed,count),0,flags,(16,127,241,249)[i&3]]
 for seed in range(65536):rows.append(case(seed,1))
 for seed in edges:
  for count in range(256):rows.append(case(seed,count))
 for seed in edges:
  for count in counts:
   for bits in range(32):rows.append(case(seed,count,0x20|(bits&7)|((bits&8)<<3)|((bits&16)<<3)))
 assert len(rows)==74240;tasks.append(('full-xor','xor',rows));rows=[]
 for x in range(0,65536,127):
  for y in (0,1,2,3,7,255,256,257,32767,32768,65535):rows.append([x&255,x>>8,y&255,y>>8,2,((x//y if y else 65535)+1)&65535,((y//x if x else 65535)+1)&65535,0x24,247])
 for bits in range(64):
  for sp in (127,247,253):rows.append([255,255,1,1,2,256,1,0x20|(bits&7)|((bits&16)<<2)|((bits&32)<<2),sp])
 assert len(rows)==5879;tasks.append(('original-divide','divide',rows))
results=[]
for name,kind,cases in tasks:
 row=next(r for r in binding['rows']if r['name']==kind);casefile=w/'native'/(name+'.cases');casefile.write_text('\n'.join(' '.join(map(str,c))for c in cases)+'\n');p=subprocess.run([str(w/'native-compare'),*row['images'],row['plan'],str(casefile)],capture_output=True,text=True);log=w/'native'/(name+'.log');log.write_text(p.stdout+p.stderr);p.check_returncode();m=json.loads(p.stdout);assert m['pairs']==len(cases);results.append(dict(name=name,kind=kind,cases=str(casefile),log=str(log),metrics=m));print(name,m,flush=True)
(w/('native-proof.json'if '--full'in sys.argv else'native-quick-proof.json')).write_text(json.dumps(dict(status='green',rows=results,scope='Actual normal CLI candidate; no installation yet. Full original protocols plus independent complete full-width seed/count/status/SP supplements. Every actual source-entry and return FP/SP, full typed parameters, source carriers, raw CPU, retained reads/writes/IO, own calls/returns and all256HWbytes checked. Only the exactly bound word cleanup transaction differs; both return-cell writes and cleanup writes are retained. Removed reads independently validate actual full AX payload. Actual old/new CPU states checked exactly through cleanup, then real common CLC/ADC/TAY instructions restore full CPU with no repair. All final memory objects/external RAM exact, every raw hardware-byte difference attributed to its own actual call.'),indent=2)+'\n')
