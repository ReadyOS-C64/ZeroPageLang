"""Complete actual source/RAM publication proof with bounded old-read witnesses."""
import json,re,subprocess,sys
from pathlib import Path
from certify import certify
sys.path.insert(0,'build/opt-after/round201/proof');from bind import assemble
sys.path.insert(0,'scripts');from optimization_report import digest
from call_calibration_protocol import oracle as word_oracle
from parameter_alias_protocol import oracle as xor_oracle
w=Path('build/opt-after/round209');out=w/'proof';rows=[];files=[Path(__file__),out/'certify.py',out/'compare.cpp',out/'compare',out/'build.log',out/'inventory-proof.json',Path('src/codegen/tass64/readonly_argument_loads.zig'),Path('build/opt-after/round202/proof/alias_shape.py')];inv=json.loads((out/'inventory-proof.json').read_text())
for p,h in inv['sha256'].items():assert digest(p)==h;files.append(Path(p))
def cases(workload):
 edges=(0,1,127,128,255,256,257,32767,32768,33023,33024,33025,65279,65280,65534,65535)
 for seed,count in [(s,1)for s in range(65536)]+[(s,c)for s in edges for c in range(256)]:yield [seed&255,seed>>8,count,0,count,xor_oracle(seed,count)if workload=='xor'else word_oracle(workload,seed,count)]
for r in json.loads((w/'probe/profile-builds.json').read_text()):
 if not r['changed']:continue
 name=r['compiler']+'-'+r['workload'];folder=out/name;folder.mkdir(exist_ok=True);images=list(map(Path,(r['reference_artifact'],r['artifact'])));texts=[Path(str(p)+'.asm').read_text()for p in images];asm=[assemble('phase-'+str(ph),text,images[ph],folder)for ph,text in enumerate(texts)];ip=out/(name+'-source.json');inventory=json.loads(ip.read_text());cert=certify(texts,asm,inventory);cert.update(images=list(map(str,images)),inventory=str(ip),source=r['source']);cp=folder/'certificate.json';cp.write_text(json.dumps(cert,indent=2)+'\n');groups=cert['groups'];assert len(groups)==1 and images[0].stat().st_size-images[1].stat().st_size==6;markers=[];checks=[];edges=[];ram=[];reads=[];labs=[a['labels']for a in asm];called=sorted(set(re.findall(r'(?m)^\s*jsr (\w+)\s*$',texts[0])));assert called==sorted(set(re.findall(r'(?m)^\s*jsr (\w+)\s*$',texts[1])));targets=[[labs[0][n],labs[1][n],i]for i,n in enumerate(called)];starts={g['first']:g for g in groups};ends={g['last']+1:g for g in groups};pubs={line:g for g in groups for line in g['pubs']}
 for g in groups:
  for line,byte,opcode in((g['first'],1,0xae),(g['first']+1,0,0xad)):
   pc=asm[0]['pc'](line);data=images[0].read_bytes();origin=int.from_bytes(data[:2],'little');assert data[pc-origin+2]==opcode and int.from_bytes(data[pc-origin+3:pc-origin+5],'little')==g['source']['addresses'][0]+byte;reads.append([pc,g['source']['addresses'][0]+byte,byte])
 for phase,a in enumerate(asm):
  lines=a['lines'];pc=a['pc'];label_lines={s.strip()[:-1]:i for i,s in enumerate(lines)if re.fullmatch(r'\w+:',s.strip())}
  for i,line in enumerate(lines):
   text=line.strip()
   if i in starts:
    markers.append([phase,pc(i),i,11,i,0,0])
    if phase:
     for byte in(1,0):markers.append([phase,pc(i),i,13,0,byte,starts[i]['source']['addresses'][phase]+byte])
   if i in ends:markers.append([phase,pc(i),i,11,i,0,0])
   m=re.search(r'\bregister=([axy])\b',text)if text.startswith(';')else None
   if m:
    fields=dict(t.split('=',1)for t in text.split()[2:]if'='in t);markers.append([phase,pc(i),i,2,i,int(fields['byte']),'axy'.index(m[1])])
   if text.startswith('; zeropage_private_parameter_store ')and'memory='in text:
    fields=dict(t.split('=',1)for t in text.split()[2:]if'='in t);assert phase==1 and i in pubs and fields['memory']==pubs[i]['actual'];markers.append([phase,pc(i),i,15,i,int(fields['byte']),labs[phase][fields['memory']]+int(fields['byte'])])
   if i in pubs:ram.append([phase,i,pubs[i]['source']['addresses'][phase]+i-pubs[i]['pubs'][0]])
   if text.startswith('; zeropage_inline_begin function=')or text.startswith('; zeropage_inline_end function='):markers.append([phase,pc(i),i,3,i,0,0])
   match=re.fullmatch(r'\s*([a-z]{3})(?:\s+(.*))?',line)
   if not match:continue
   if not any(g['first']<=i<=g['last']for g in groups):checks.append([phase,pc(i),i])
   op,arg=match.groups()
   if op in('jmp','jsr','bcc','bcs','beq','bne','bmi','bpl','bvc','bvs'):assert arg in label_lines;edges.append([phase,pc(i),labs[phase][arg],label_lines[arg]])
 header=[labs[0]['benchmark'],labs[1]['benchmark'],0,0,0,0,len(cert['spans']),0,len(markers),len(targets),len(edges),len(checks),69632];plan=folder/'plan.txt';text=' '.join(map(str,header))+'\n'+''.join(' '.join(map(str,row))+'\n'for group in(cert['spans'],markers,targets,edges,checks)for row in group);text+=str(len(reads))+'\n'+''.join(' '.join(map(str,row))+'\n'for row in reads)+str(len(ram))+'\n'+''.join(' '.join(map(str,row))+'\n'for row in ram)+''.join(' '.join(map(str,row))+'\n'for row in cases(r['workload']));plan.write_text(text);q=subprocess.run([str(out/'compare'),*map(str,images),str(plan)],capture_output=True,text=True);log=folder/'run.log';log.write_text(q.stdout+q.stderr);q.check_returncode();observed=json.loads(q.stdout);assert observed['pairs']==69632;rows.append(dict(profile=r['compiler'],workload=r['workload'],observed=observed,certificate=str(cp),plan=str(plan)));files.extend([ip,cp,plan,log,Path(r['source']),*[Path(str(p)+ext)for p in images for ext in('','.asm','.labels','.zpmap.json')]])
 for a in asm:files+=a['files']
 print(name,observed,flush=True)
assert len(rows)==5
(out/'source-proof.json').write_text(json.dumps(dict(status='green',fresh_source_pairs=348160,rows=rows,method='Independent original raw AST/full-u16 slot/ordinary allocation/complete alias/recursive scalar purity and exact six-line packet certificates precede348160 actual paired MOS6510 runs: every16bit seed/count1 plus16edges/every count per profile. Complete actual old A/X versus new mapped-RAM source words retain formal and actual object-byte identity. Each deleted old effective RAM read is matched in order to an explicit actual mapped-RAM witness with exact canonical address/byte/value; all other actual effective reads and all nonpointer writes/HW/mapped/external RAM remain ordered/exact. RAM observations never supply CPU inputs. Exact raw CPU at packet entry/exit, every outside retained instruction and all physical/root/logical boundaries. Source D-clear/four rotating SPs; arbitrary-status packet equivalence separate. No global read-journal, register or hardware masks; pinned Peddle PLA callback limit remains.',sha256={str(p):digest(p)for p in files}),indent=2)+'\n')
