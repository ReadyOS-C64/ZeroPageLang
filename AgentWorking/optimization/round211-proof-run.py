"""Fresh complete source-protocol replay; independent type/edit/event certificates."""
import json,re,subprocess,sys
from pathlib import Path
from certify import certify
sys.path.insert(0,'build/opt-after/round201/proof');from bind import assemble
sys.path.insert(0,'scripts');from optimization_report import digest
from call_calibration_protocol import oracle
w=Path('build/opt-after/round211');out=w/'proof';rows=[];files=[Path(__file__),out/'certify.py',out/'compare.cpp',out/'compare',out/'build.log',out/'engine.py',out/'inventory-proof.json'];inv=json.loads((out/'inventory-proof.json').read_text())
for p,h in inv['sha256'].items():assert digest(p)==h;files.append(Path(p))
def cases(workload):
 edges=(0,1,127,128,255,256,257,32767,32768,33023,33024,33025,65279,65280,65534,65535)
 for seed,count in [(s,1)for s in range(65536)]+[(s,c)for s in edges for c in range(256)]:yield [seed&255,seed>>8,count,0,count,oracle(workload,seed,count)]
for r in json.loads((w/'stage-d/profile-builds.json').read_text()):
 if not r['changed']:continue
 name=r['compiler']+'-'+r['workload'];folder=out/name;folder.mkdir(exist_ok=True);images=list(map(Path,(r['reference_artifact'],r['artifact'])));texts=[Path(str(p)+'.asm').read_text()for p in images];asm=[assemble('phase-'+str(ph),text,images[ph],folder)for ph,text in enumerate(texts)];ip=out/(name+'-source.json');cert=certify(texts,asm,json.loads(ip.read_text()));cert.update(images=list(map(str,images)),inventory=str(ip),source=r['source']);cp=folder/'certificate.json';cp.write_text(json.dumps(cert,indent=2)+'\n');groups=cert['groups'];markers=[];checks=[];edges=[];ram=[];operands=[];dynamic=[];rams={r['line']:r for r in cert['ram_sources']};labs=[a['labels']for a in asm];called=sorted(set(re.findall(r'(?m)^\s*jsr (\w+)\s*$',texts[0])));assert called==sorted(set(re.findall(r'(?m)^\s*jsr (\w+)\s*$',texts[1])));targets=[[labs[0][n],labs[1][n],i]for i,n in enumerate(called)];storeby={s['line']:s for s in cert['stores']};logical={g['logical_begin']for g in groups if g['kind']=='carry'}
 for phase,a in enumerate(asm):
  lines=a['lines'];pc=a['pc'];label_lines={s.strip()[:-1]:i for i,s in enumerate(lines)if re.fullmatch(r'\w+:',s.strip())}
  for i,line in enumerate(lines):
   text=line.strip()
   for gi,g in enumerate(groups):
    if i==g['first']:
     markers.append([phase,pc(i),i,11,i,0,0])
     if g['kind']=='x'and phase==1:markers.append([phase,pc(i),i,18,gi,1,1])
    if i==g['last']+1 and g['kind']=='x':markers.append([phase,pc(i),i,19,gi,0,0])
    if g['kind']=='x':
     if phase==0 and i in(g['first'],g['last']):operands.append([phase,pc(i),g['addresses'][int(i==g['last'])],gi,int(i==g['last'])])
     if phase==1 and i==g['last']:operands.append([phase,pc(i),g['addresses'][2],gi,0])
   inside=any(g['first']<=i<=g['last']for g in groups)
   oldinst=re.fullmatch(r'\s*([a-z]{3})(?:\s+(.*))?',asm[0]['lines'][i])
   if oldinst and not inside:markers.append([phase,pc(i),i,11,i,0,0])
   if phase==0 and i in storeby:
    s=storeby[i];markers.append([phase,pc(i),i,2,i,s['byte'],s['byte']]);dynamic.append([pc(i),s['address'],s['byte']])
   m=re.search(r'\bregister=([axyc])\b',text)if text.startswith(';')else None
   if m:
    f=dict(t.split('=',1)for t in text.split()[2:]if'='in t);markers.append([phase,pc(i),i,2,i,int(f['byte']),'axyc'.index(m[1])])
   if i in rams:
    source=rams[i];markers.append([phase,pc(i),i,15,i,source['byte'],source['addresses'][phase]]);ram.append([phase,i,source['addresses'][phase]])
   if text.startswith('; zeropage_inline_begin function=')or text.startswith('; zeropage_inline_end function='):markers.append([phase,pc(i),i,12 if i in logical else 3,i,0,0])
   match=re.fullmatch(r'\s*([a-z]{3})(?:\s+(.*))?',line)
   if not match:continue
   op,arg=match.groups()
   if op in('jmp','jsr','bcc','bcs','beq','bne','bmi','bpl','bvc','bvs'):assert arg in label_lines;edges.append([phase,pc(i),labs[phase][arg],label_lines[arg]])
 header=[labs[0]['benchmark'],labs[1]['benchmark'],0,0,0,0,len(cert['spans']),0,len(markers),len(targets),len(edges),len(checks),69632];plan=folder/'plan.txt';plan.write_text(' '.join(map(str,header))+'\n'+''.join(' '.join(map(str,row))+'\n'for group in(cert['spans'],markers,targets,edges,checks)for row in group)+'0\n'+str(len(ram))+'\n'+''.join(' '.join(map(str,row))+'\n'for row in ram)+str(len(operands))+'\n'+''.join(' '.join(map(str,row))+'\n'for row in operands)+str(len(dynamic))+'\n'+''.join(' '.join(map(str,row))+'\n'for row in dynamic)+''.join(' '.join(map(str,row))+'\n'for row in cases(r['workload'])));q=subprocess.run([str(out/'compare'),*map(str,images),str(plan)],capture_output=True,text=True);log=folder/'run.log';log.write_text(q.stdout+q.stderr);q.check_returncode();observed=json.loads(q.stdout);assert observed['pairs']==69632;rows.append(dict(profile=r['compiler'],workload=r['workload'],observed=observed,certificate=str(cp),plan=str(plan)));files.extend([ip,cp,plan,log,Path(r['source']),*[Path(str(p)+ext)for p in images for ext in('','.asm','.labels','.zpmap.json')]])
 for a in asm:files+=a['files']
 print(name,observed,flush=True)
assert len(rows)==5
(out/'source-proof.json').write_text(json.dumps(dict(status='green',fresh_source_pairs=348160,rows=rows,method='Five full compiled programs/69632 pairs each: all16bit seeds/count1 plus16edges/every count. Independent original loaded AST/full scalar type/local mutability and effect closure, complete allocation and whole-emission edit certificates. Actual complete parameter YA or Y+actual C and actual whole mutable/const assignment AX publications compare against old RAM stores; all retained RAM carriers/typed aliases exact. Cross-X groups only their certified actual left/right reads and actual X into equal source-role values. All other memory and HW events remain ordered/exact. Raw CPU at every outside original instruction (including elided stores), every group entry/exit, physical/public/root and all other logical boundaries. All mapped retained RAM and external RAM exact; deleted ordinary private cells are independently certified. No CPU values supplied by shadows, arbitrary state masks or global read suppression. Source D-clear/four rotating SPs; backend status grids separate. Peddle PLA callback limit retained.',sha256={str(p):digest(p)for p in files}),indent=2)+'\n')
