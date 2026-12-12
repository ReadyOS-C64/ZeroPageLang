"""Certify exact operand edits; compare actual native execution at every retained instruction."""
import json,subprocess,sys
from pathlib import Path
from shape import certify,inst
sys.path.insert(0,'build/opt-after/round201/proof');from bind import assemble
sys.path.insert(0,'scripts');from optimization_report import digest
w=Path('build/opt-after/round205');out=w/'proof'
def bind(texts,images,folder,entry,mode,backend=False,width=0,full=0):
 asm=[assemble('phase-'+str(p),s,images[p],folder)for p,s in enumerate(texts)];cert=certify(texts,asm);groups=cert['groups'];mapping=cert['mapping'];steps=[];covered=set()
 for index,g in enumerate(groups):
  a,b=g['old_start'],g['new_start'];stopA,stopB=g['old_end'],g['new_end'];steps.append([asm[0]['pc'](a),asm[1]['pc'](b),asm[0]['pc'](stopA),asm[1]['pc'](stopB),sum(inst(s)is not None for s in asm[0]['lines'][a:stopA]),sum(inst(s)is not None for s in asm[1]['lines'][b:stopB]),index]);covered.update(range(a,stopA))
 for i,j in mapping.items():
  if i in covered or not inst(asm[0]['lines'][i]):continue
  assert inst(asm[0]['lines'][i])==inst(asm[1]['lines'][j]);steps.append([asm[0]['pc'](i),asm[1]['pc'](j),0,0,1,1,-1])
 assert len({s[0]for s in steps})==len(steps)
 spans=[]
 for a,b in zip(asm[0]['inventory']['sections'],asm[1]['inventory']['sections'],strict=True):
  if a['kind']!='code'and a['size']:spans.append([a['start'],b['start'],a['size']])
 labs=[s['labels']for s in asm];plan=folder/'plan.txt';header=[labs[0][entry],labs[1][entry],len(steps),len(groups),len(spans),mode,int(backend),labs[0].get('f_a',0),labs[1].get('f_a',0),width,full]
 text=' '.join(map(str,header))+'\n'+''.join(' '.join(map(str,s))+'\n'for s in spans+steps)
 for g in groups:
  text+=str(g['width'])+'\n'
  for a,b in zip(g['left_bytes'],g['right_bytes'],strict=True):text+=' '.join(map(str,[a['address'],a['after_address'],b.get('address',-1),b.get('literal',0)]))+'\n'
 plan.write_text(text);report=folder/'certificate.json';report.write_text(json.dumps(cert,indent=2)+'\n');return plan,report,asm

def profiles():
 rows=[];files=[Path(__file__),out/'shape.py',out/'compare.cpp',out/'compare',out/'build.log']
 for b in json.loads((w/'commute-probe/profile-builds.json').read_text()):
  if not b['changed']:continue
  a=b['reference_artifact'];images=[Path(a),Path(b['artifact'])];folder=out/(b['compiler']+'-'+b['workload']);folder.mkdir(exist_ok=True);texts=[Path(str(p)+'.asm').read_text()for p in images];mode=3 if b['workload']=='byte_nested'else 2 if b['workload']=='nested'else 1;plan,report,asm=bind(texts,images,folder,'benchmark',mode)
  q=subprocess.run([str(out/'compare'),*map(str,images),str(plan)],capture_output=True,text=True);log=folder/'run.log';log.write_text(q.stdout+q.stderr);q.check_returncode();observed=json.loads(q.stdout);assert observed['pairs']==69632;print(b['compiler'],observed,flush=True);rows.append(dict(compiler=b['compiler'],workload=b['workload'],observed=observed,certificate=str(report)));files.extend([Path(b['source']),plan,report,log,*[Path(str(p)+ext)for p in images for ext in('','.asm','.labels','.zpmap.json')]])
  for s in asm:files+=s['files']
  q=subprocess.run([str(out/'compare'),*map(str,images),str(plan),'corrupt-actual-operand'],capture_output=True,text=True);log=folder/'negative.log';log.write_text(q.stdout+q.stderr);assert q.returncode!=0 and'rawCPU=1'in q.stderr;files.append(log)
 assert len(rows)==6
 (out/'source-proof.json').write_text(json.dumps(dict(status='green',source_pairs=sum(r['observed']['pairs']for r in rows),rows=rows,negative_cases=len(rows),method='Independent exact assembly permutation and ordinary static-frame bounds, independent byte facts prove complete incoming A/AX equals RHS. Only certified pure ALU groups may reorder reads. Native MOS6510 execution compares raw A/X/Y/P/SP before every retained instruction and after every group, every unmodified instruction actual data/HW read/write event in order, canonical source publication and logical-boundary text/values retained, actual old/new group reads bound to named operands and incoming registers, all mapped data and external RAM, normalized validated actual JSR return-address bytes and every observed hardware event, plus independent integer oracle for all65536 input seeds at count1 and16edges/all256counts per changed profile. D-clear source domain, four rotating SPs. No CPU inputs from shadow values, source/register/hardware masks or globally unordered streams.',sha256={str(p):digest(p)for p in files}),indent=2)+'\n')
if __name__=='__main__':profiles()
