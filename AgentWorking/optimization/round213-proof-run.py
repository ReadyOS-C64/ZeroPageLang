"""Actual complete source replay with independently bound edits/types/events."""
import json,re,subprocess,sys
from pathlib import Path
from certify import certify,inst
sys.path.insert(0,'scripts');from optimization_report import digest
from call_calibration_protocol import oracle as word_oracle
from parameter_alias_protocol import oracle as xor_oracle
from byte_call_protocol import oracle as byte_oracle
sys.path.insert(0,'build/opt-after/round201/proof');from bind import assemble
w=Path('build/opt-after/round213');out=w/'proof';quick='--quick'in sys.argv;rows=[];files=[Path(__file__),out/'certify.py',out/'compare.cpp',out/'compare',out/'engine.py',out/'inventory-proof.json']
def cases(workload):
 if workload.startswith('byte_'):
  for seed in range(256):
   for sample in range(256):yield [seed,sample,1,0,1,byte_oracle(workload,seed,sample,1)]
  edges=(0,1,2,3,63,64,65,127,128,129,158,159,160,161,254,255)
  for seed in edges:
   for sample in edges:
    for count in range(256):yield [seed,sample,count,0,count,byte_oracle(workload,seed,sample,count)]
 else:
  edges=(0,1,127,128,255,256,257,32767,32768,33023,33024,33025,65279,65280,65534,65535)
  for seed,count in [(s,1)for s in range(65536)]+[(s,c)for s in edges for c in range(256)]:yield [seed&255,seed>>8,count,0,count,xor_oracle(seed,count)if workload=='xor'else word_oracle(workload,seed,count)]
for r in json.loads((w/'stage-combined/profile-builds.json').read_text()):
 if not r['changed']:continue
 name=r['compiler']+'-'+r['workload'];folder=out/name;images=list(map(Path,(r['reference_artifact'],r['artifact'])));texts=[Path(str(p)+'.asm').read_text()for p in images];assembled=[assemble(str(ph),text,images[ph],folder)for ph,text in enumerate(texts)];inventory=out/(name+'-source.json');cert=certify(texts,assembled,json.loads(inventory.read_text()));markers=[];edges=[];ram=[];drops=[];groups=cert['groups'];mapping={int(k):v for k,v in cert['mapping'].items()};inverse={v:k for k,v in mapping.items()};publications={p['old_line']:p for p in cert['publications']};labels=[a['labels']for a in assembled];called=sorted(set(re.findall(r'(?m)^\s*jsr (\w+)\s*$',texts[0])));assert called==sorted(set(re.findall(r'(?m)^\s*jsr (\w+)\s*$',texts[1])));targets=[[labels[0][n],labels[1][n],i]for i,n in enumerate(called)]
 for ph,a in enumerate(assembled):
  lines=a['lines'];pc=a['pc'];label_lines={l.strip()[:-1]:i for i,l in enumerate(lines)if re.fullmatch(r'\w+:',l.strip())}
  for i,line in enumerate(lines):
   original=i if ph==0 else inverse.get(i);inside=any(g['first'if ph==0 else'new_first']<=i<g['stop'if ph==0 else'new_stop']for g in groups)
   for g in groups:
    for oldkey,newkey in [('first','new_first'),('stop','new_stop')]:
     if i==g[oldkey if ph==0 else newkey]:markers.append([ph,pc(i),i,11,g[oldkey],0,0])
   if inst(line)and not inside:
    assert original is not None;markers.append([ph,pc(i),i,11,original,0,0])
   if original in publications:
    p=publications[original];f=p['fields'];byte=int(f['byte'])
    if 'register'in f:markers.append([ph,pc(i),i,2,original,byte,'axyc'.index(f['register'])])
    else:
     address=labels[ph][f['memory']]+byte;markers.append([ph,pc(i),i,15,original,byte,address]);ram.append([ph,i,address])
   operation=inst(line)
   if operation and operation[0]in('jsr','jmp','bcc','bcs','beq','bne','bmi','bpl','bvc','bvs'):
    if original is None:assert operation[0]=='bcc'and operation[1].startswith('zeropage_stack_bias_carry_');continue
    assert operation[1]in label_lines;edges.append([ph,pc(i),labels[ph][operation[1]],label_lines[operation[1]]])
 for gi,g in enumerate(groups):
  if g['push']is not None:drops.append([assembled[0]['pc'](g['push']),assembled[0]['pc'](g['pop']),gi])
 data=list(cases(r['workload']))
 if quick:data=data[:32]+data[-32:]
 stack=cert['stack'];header=[labels[0]['benchmark'],labels[1]['benchmark'],stack['zp']['sp'],stack['zp']['fp'],stack['base'],stack['size'],len(cert['spans']),0,len(markers),len(targets),len(edges),0,len(data)];plan=folder/('quick.txt'if quick else'plan.txt');text=' '.join(map(str,header))+'\n'+''.join(' '.join(map(str,row))+'\n'for section in(cert['spans'],markers,targets,edges)for row in section);text+='0\n'+str(len(ram))+'\n'+''.join(' '.join(map(str,row))+'\n'for row in ram)+'0\n0\n'+str(len(drops))+'\n'+''.join(' '.join(map(str,row))+'\n'for row in drops)+''.join(' '.join(map(str,row))+'\n'for row in data);plan.write_text(text);q=subprocess.run([str(out/'compare'),*map(str,images),str(plan)],capture_output=True,text=True);log=folder/('quick.log'if quick else'run.log');log.write_text(q.stdout+q.stderr);print(name,q.returncode,q.stdout.strip(),q.stderr.strip(),flush=True);q.check_returncode();observed=json.loads(q.stdout);rows.append(dict(profile=r['compiler'],workload=r['workload'],observed=observed,plan=str(plan)));files.extend([inventory,plan,log,*[p for a in assembled for p in a['files']]])
(out/('quick-proof.json'if quick else'source-proof.json')).write_text(json.dumps(dict(status='green',quick=quick,pairs=sum(r['observed']['pairs']for r in rows),rows=rows,method='Six complete actually compiled source profiles with independent original AST/full type/frame and whole-text edit/demand certificates. Real inputs, independent word/XOR/byte oracles, exact raw CPU at each retained outside instruction and every group endpoint, physical JSR/RTS boundaries; all real source publications/RAM carriers and ordered actual operand/IO/memory/stack events. Only the exact certified old spill pair is removed; actual saved value/SP and direct-PLA boundary checked. Explicit ordinary free-slot JSR/RTS idle bus read is recorded as an idle event without consuming a value; all actual live return bytes/caller stack remain exact. Complete mapped frames/static sections, external RAM and restored FP/SP compare. Source D-clear/four rotating hardware SP contexts; backend arbitrary-status grid is separate. Not an all-state Cartesian theorem.',sha256={str(p):digest(p)for p in files}),indent=2)+'\n')
