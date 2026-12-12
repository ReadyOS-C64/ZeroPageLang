import copy,json,re,subprocess,sys
from pathlib import Path
from certify import certify
sys.path.insert(0,'build/opt-after/round201/proof');from bind import assemble
sys.path.insert(0,'scripts');from optimization_report import digest
w=Path('build/opt-after/round211');out=w/'proof';files=[Path(__file__)];static=[];runtime=[];builds=[r for r in json.loads((w/'stage-d/profile-builds.json').read_text())if r['changed']]
for r in builds:
 name=r['compiler']+'-'+r['workload'];folder=out/name;texts=[Path(p+'.asm').read_text()for p in(r['reference_artifact'],r['artifact'])];ip=out/(name+'-source.json');inventory=json.loads(ip.read_text());asm=[assemble('negative-phase-'+str(ph),text,Path((r['reference_artifact'],r['artifact'])[ph]),folder)for ph,text in enumerate(texts)];cert=certify(texts,asm,inventory)
 mutations=[]
 for store in cert['stores'][:1]:
  for old,new in(('byte=0','byte=1'),('binding='+cert['deleted'][store['label']]['binding'],'binding=other'),('register=a','register=x')):
   lines=texts[1].splitlines();assert old in lines[store['line']];lines[store['line']]=lines[store['line']].replace(old,new);mutations.append((name+'-'+old.split('=')[0],texts[0],'\n'.join(lines)+'\n',inventory))
 for g in cert['groups']:
  if g['kind']=='carry':
   for old,new in(('byte=1 register=c','byte=0 register=c'),('byte=1 register=c','byte=1 register=x')):
    mutations.append((name+'-carry-'+new,texts[0],texts[1].replace(old,new),inventory))
  else:
   lines=texts[0].splitlines();prev=next(i for i in range(g['first']-1,-1,-1)if lines[i].strip()=='stx '+g['right']+'+1');lines[prev]='    inx';mutations.append((name+'-stale-x','\n'.join(lines)+'\n',texts[1],inventory))
 bad=copy.deepcopy(inventory)
 targets=[*cert['deleted'].values(),*[g for g in cert['groups']if g['kind']=='carry']]
 if targets:
  owner=targets[0]['owner'];next(f for f in bad['functions']if f['name']==owner)['exported']=True;mutations.append((name+'-public-owner',*texts,bad))
 for title,old,new,inv in mutations:
  try:certify((old,new),asm,inv)
  except (AssertionError,StopIteration,AttributeError):static.append(title)
  else:raise AssertionError('accepted '+title)
 # A metadata identity corruption preserves every machine instruction and value.
 raw=(folder/'plan.txt').read_text().splitlines();header=list(map(int,raw[0].split()));nspan,ncell,nmarker=header[6:9];start=1+nspan+ncell;markerrows=[list(map(int,s.split()))for s in raw[start:start+nmarker]];pub=next(m for m in markerrows if m[0]==1 and m[3]==2)
 for title,field,value in [('equal-valued-wrong-source-identity',4,pub[4]+10000),('wrong-actual-carrier',6,(pub[6]+1)%3)]:
  chosen=pub if field==4 else next((m for m in markerrows if m[0]==1 and m[3]==2 and m[6]==3),[m for m in markerrows if m[0]==1 and m[3]==2 and m[5]==1 and m[6]==1][-1]);value=value if field==4 else 2;lines=raw.copy();idx=start+markerrows.index(chosen);changed=chosen.copy();changed[field]=value;lines[idx]=' '.join(map(str,changed));h=header.copy();h[-1]=16;lines[0]=' '.join(map(str,h));plan=folder/(title+'.txt');plan.write_text('\n'.join(lines)+'\n');q=subprocess.run([str(out/'compare'),r['reference_artifact'],r['artifact'],str(plan)],capture_output=True,text=True);log=folder/(title+'.log');log.write_text(q.stdout+q.stderr);assert q.returncode!=0 and 'rawCPU=1'in q.stderr,(title,q.stdout,q.stderr);runtime.append(dict(profile=name,kind=title,exit=q.returncode));files.extend([plan,log])
 for a in asm:files+=a['files']
files.append(out/'compare.cpp');s=(out/'compare.cpp').read_text().replace('bool valid=true,now=false;', 'bool valid=true,now=false,inject=false,injected=false;')
s=s.replace('returns.fill({});events.clear();groupValues.clear();', 'injected=false;returns.fill({});events.clear();groupValues.clear();')
needle='unsigned flags=getP();stepInstruction();incoming=0;'
assert needle in s
s=s.replace(needle,'''unsigned flags=getP();stepInstruction();if(now&&inject&&!injected&&op==0xad){injected=true;auto original=cpu();unsigned resume=reg.pc,oldIp=ip,oldOp=op;memory[0xce10]=0x48;memory[0xce11]=0x68;setPc(0xce10);ip=0xce10;op=0x48;effective=-1;stepInstruction();ip=0xce11;op=0x68;stepInstruction();setPc(resume);ip=oldIp;op=oldOp;std::fprintf(stderr,"extra actual PHA/PLA rawCPU=%u\\n",original==cpu());}incoming=0;''').replace('Machine a,b;b.now=true;', 'Machine a,b;b.now=true;b.inject=true;')
source=out/'negative-compare.cpp';source.write_text(s);engine=out/'negative-compare';q=subprocess.run(['/usr/bin/clang++','-O3','-std=c++20','-DNDEBUG','-Ithird_party/peddle',str(source),*[str(Path('third_party/peddle/Peddle')/n)for n in('Peddle.cpp','PeddleDebugger.cpp','PeddleDisassembler.cpp','StrWriter.cpp')],'-o',str(engine)],capture_output=True,text=True);log=out/'negative-build.log';log.write_text(q.stdout+q.stderr);q.check_returncode();r=builds[0];folder=out/(r['compiler']+'-'+r['workload']);q=subprocess.run([str(engine),r['reference_artifact'],r['artifact'],str(folder/'plan.txt')],capture_output=True,text=True);log=out/'extra-hardware.log';log.write_text(q.stdout+q.stderr);assert q.returncode!=0 and'extra actual PHA/PLA rawCPU=1'in q.stderr and'rawCPU=1 event='in q.stderr;runtime.append(dict(kind='actual extra PHA/PLA equal CPU',exit=q.returncode));files.extend([source,engine,log,out/'negative-build.log'])
(out/'negative-proof.json').write_text(json.dumps(dict(status='green',static_negative_cases=len(static),runtime_negative_cases=len(runtime),static=static,runtime=runtime,method='Independent type/edit certificate rejects wrong source bindings/byte roles/carriers, stale X establishment and public owners. Ten actual full-source replay negatives preserve PRG code while corrupting publication source identity or actual register recipe. An additional native engine executes real PHA/PLA after LDA, returns raw CPU exactly, and is rejected by ordered hardware/memory events.',sha256={str(p):digest(p)for p in files}),indent=2)+'\n');print(len(static),'static;',len(runtime),'runtime adverse controls green')
