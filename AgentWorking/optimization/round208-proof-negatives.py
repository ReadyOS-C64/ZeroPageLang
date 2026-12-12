"""Adverse full-type/group/observer proofs and actual source/HW controls."""
import copy,json,subprocess,sys
from pathlib import Path
from certify import certify
sys.path.insert(0,'build/opt-after/round201/proof');from bind import assemble
sys.path.insert(0,'scripts');from optimization_report import digest
w=Path('build/opt-after/round208');out=w/'proof';folder=out/'zeropage-static-leaf';cert=json.loads((folder/'certificate.json').read_text());images=list(map(Path,cert['images']));texts=[Path(str(p)+'.asm').read_text()for p in images];asm=[assemble('phase-'+str(ph),text,images[ph],folder)for ph,text in enumerate(texts)];inv=json.loads(Path(cert['inventory']).read_text());g=cert['groups'][0];static=[];runtime=[];files=[Path(__file__),out/'certify.py',folder/'certificate.json',Path(cert['inventory']),folder/'plan.txt',out/'compare',out/'compare.cpp',out/'build.log']
def reject(name,data=inv,pair=texts):
 try:certify(pair,asm,data)
 except(AssertionError,KeyError,IndexError,TypeError,ValueError):static.append(name);return
 raise AssertionError('accepted '+name)
for ty in({'u8':{}},{'i16':{}},{'pointer':{'child':{'scalar':'u8'},'is_volatile':False,'is_many':False}}):
 d=copy.deepcopy(inv);next(f for f in d['functions']if f['name']==g['owner'])['params'][-1]['ty']=ty;reject('source parameter '+str(ty),d)
for field,value in(('kind','local'),('size',1),('declared_type',{'u8':{}})):
 d=copy.deepcopy(inv);next(s for f in d['layouts']if f['name']==g['owner']for s in f['slots']if s['name']==g['binding'])[field]=value;reject('slot '+field,d)
d=copy.deepcopy(inv);next(f for f in d['functions']if f['name']==g['owner'])['exported']=True;reject('public callee',d)
d=copy.deepcopy(inv);next(f for f in d['layouts']if f['name']==g['owner'])['root_reason']='explicit';reject('configured callee ABI root',d)
d=copy.deepcopy(inv);next(f for f in d['functions']if f['name']==g['owner'])['body'][0]['var_decl']['mutable']=True;reject('unproved mutable computation',d)
for key in('closed','image_unobserved','hardware_unobserved'):
 d=copy.deepcopy(inv);d[key]=False;reject(key,d)
for line,text in((g['first']+1,'    tax'),(g['first']+6,'    sec'),(g['first']+7,'    php'),(g['last'],'    tya\ninterior_entry:'),(g['first']+3,'; forged word publication')):
 pair=[t.splitlines()for t in texts];pair[1][line]=text;reject('uncertified edit at '+str(line),pair=['\n'.join(t)+'\n'for t in pair])
plan=folder/'plan.txt';lines=plan.read_text().splitlines();header=list(map(int,lines[0].split()));first=1+header[6]+header[7];markers=range(first,first+header[8]);high=next(i for i in markers if(r:=lines[i].split())[0]=='1'and r[3]=='2'and int(r[4])==g['pubs'][1]);state=next(int(lines[i].split()[4])for i in markers if (r:=lines[i].split())[0]=='1'and r[3]=='2'and int(r[4])<g['pubs'][0]and int(r[6])==1)
def run(name,data):
 p=out/(name+'.txt');p.write_text('\n'.join(data)+'\n');q=subprocess.run([str(out/'compare'),*map(str,images),str(p)],capture_output=True,text=True);log=out/(name+'.log');log.write_text(q.stdout+q.stderr);assert q.returncode!=0 and'rawCPU=1'in q.stderr;files.extend([p,log]);runtime.append(dict(name=name,returncode=q.returncode));return q
bad=lines.copy();v=bad[high].split();v[4]=str(state);bad[high]=' '.join(v);run('equal-valued-wrong-formal-high-identity',bad)
bad=lines.copy();v=bad[high].split();v[-1]='1';bad[high]=' '.join(v);run('wrong-real-high-register',bad)
bad=lines.copy();h=header.copy();h[8]-=1;bad[0]=' '.join(map(str,h));del bad[high];run('missing-complete-word-high',bad)
s=(out/'compare.cpp').read_text().replace('bool valid=true,now=false;','bool valid=true,now=false,inject=false,injected=false;');needle='ip=reg.pc;op=memory[ip];isp=reg.sp;pushes=0;effective=effectiveRead();';assert s.count(needle)==1;s=s.replace(needle,'''if(inject&&!injected){auto it=markers.find(reg.pc);if(it!=markers.end())for(auto m:it->second)if(m.tag==11){injected=true;auto oldCpu=cpu();unsigned saved=reg.pc;auto x=memory[0x200],y=memory[0x201];memory[0x200]=0x48;memory[0x201]=0x68;setPc(0x200);for(unsigned k=0;k<2;++k){ip=reg.pc;op=memory[ip];isp=reg.sp;pushes=0;effective=-1;stepInstruction();}memory[0x200]=x;memory[0x201]=y;setPc(saved);std::fprintf(stderr,"extra actual PHA/PLA rawCPU=%u\\n",cpu()==oldCpu);}}
   '''+needle);s=s.replace('Machine a,b;b.now=true;','Machine a,b;b.now=true;b.inject=true;');source=out/'negative-compare.cpp';source.write_text(s);engine=out/'negative-compare';q=subprocess.run(['/usr/bin/clang++','-O3','-std=c++20','-DNDEBUG','-Ithird_party/peddle',str(source),*[str(Path('third_party/peddle/Peddle')/n)for n in('Peddle.cpp','PeddleDebugger.cpp','PeddleDisassembler.cpp','StrWriter.cpp')],'-o',str(engine)],capture_output=True,text=True);log=out/'negative-build.log';log.write_text(q.stdout+q.stderr);q.check_returncode();q=subprocess.run([str(engine),*map(str,images),str(plan)],capture_output=True,text=True);log=out/'extra-hardware.log';log.write_text(q.stdout+q.stderr);assert q.returncode!=0 and'extra actual PHA/PLA rawCPU=1'in q.stderr and'rawCPU=1 event='in q.stderr;files.extend([source,engine,log,out/'negative-build.log']);runtime.append(dict(name='real extra PHA/PLA equal CPU',returncode=q.returncode))
(out/'negative-proof.json').write_text(json.dumps(dict(status='green',static_negative_cases=len(static),runtime_negative_cases=len(runtime),static_cases=static,runtime_cases=runtime,method='17 independent source type/frame/root/observer and exact packet-edit corruptions reject. Four actual source controls reject equal-valued wrong formal high identity, wrong real carrier, missing complete word high and extra actual PHA/PLA despite equal final raw CPU. Separate adverse engine retains positive engine/images unchanged.',sha256={str(p):digest(p)for p in files}),indent=2)+'\n');print(len(static),'static and',len(runtime),'runtime controls green')
