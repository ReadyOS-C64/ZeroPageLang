"""Additional unaccepted full native-function decimal/status/SP feasibility probe."""
import json,subprocess
from pathlib import Path
w=Path('build/opt-after/round259');raw=(w/'native-final.cpp').read_text();old='for(unsigned i=0;i<9;++i)if(memory[0x4000+i]!=board[i])return false;cycles+=clock;';assert raw.count(old)==1;raw=raw.replace(old,'if(fn!=stageOwner)for(unsigned i=0;i<9;++i)if(memory[0x4000+i]!=board[i])return false;cycles+=clock;');old=' if(mode=="renderer"){';assert raw.count(old)==1
raw=raw.replace(old,''' if(mode=="focused"){
  a.roles[0]=b.roles[0]=a.stageOwner;
  constexpr unsigned fsps[]={0,127,249,253};
  for(unsigned cell=0;cell<256;++cell)for(unsigned bits=0;bits<64;++bits)for(unsigned sp:fsps){
   unsigned index=(cell*17+bits)&255,cursor=(cell+bits*3)&255;
   if(!check(0,{0x400,0xd800,cell,index,cursor},status(bits),sp,false,{}))return 5;
  }
  for(unsigned cell:{0u,1u,2u,255u})for(unsigned index=0;index<256;++index)for(unsigned selected=0;selected<2;++selected)for(unsigned d=0;d<2;++d)for(unsigned sp:fsps){
   if(!check(0,{0x400,0xd800,cell,index,selected?index:((index+1)&255)},status((index&55)|(d?8:0)),sp,false,{}))return 5;
  }
 }else if(mode=="renderer"){''');(w/'focused-final.cpp').write_text(raw);cmd=['/usr/bin/clang++','-std=c++20','-O2','-Ithird_party/peddle',str(w/'focused-final.cpp'),*[str(Path('third_party/peddle/Peddle')/n)for n in('Peddle.cpp','PeddleDebugger.cpp','PeddleDisassembler.cpp','StrWriter.cpp')],'-o',str(w/'focused-final')];q=subprocess.run(cmd,capture_output=True,text=True);(w/'focused-final-build.log').write_text(q.stdout+q.stderr);q.check_returncode();rows=[]
for original in json.load(open(w/'prototype-results.json'))['rows']:
 row=dict(original,before=str(w/'applications'/('tictactoe_'+original['name']+'-before.prg')),after=str(w/'applications'/('tictactoe_'+original['name']+'-after.prg')))
 q=subprocess.run([str(w/'focused-final'),row['before'],row['after'],row['plan'],'focused',str(w/('focused-'+row['name']+'.jsonl'))],capture_output=True,text=True);(w/('focused-'+row['name']+'.log')).write_text(q.stdout);(w/('focused-'+row['name']+'-diagnostics.log')).write_text(q.stderr);q.check_returncode();r=json.loads(q.stdout);assert r['status']=='green'and r['pairs']==81920 and r['regressions']==0;rows.append(dict(name=row['name'],result=r));print(row['name'],r,flush=True)
(w/'focused-results.json').write_text(json.dumps(dict(status='green',rows=rows,total_pairs=sum(r['result']['pairs']for r in rows),method='Exact same full actual native function/source/call/inline/rawCPU/typedformals/orderedwrites/actualmemory/HW/realreturn checker as renderer probe. Only unrelated Board-argument oracle disabled for a function without a Board argument, as in accepted R257 checker; all actual page4000 writes/final bytes compare. Additional nativeD1 evidence does not broaden existing source Dclear ABI.',sha256={str(p):sha(p)for p in files}),indent=2)+'\n')
