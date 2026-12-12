"""Additional current complete-function decimal/status/SP target comparisons."""
import json,subprocess
from pathlib import Path
w=Path('build/opt-after/round260');raw=(w/'native.cpp').read_text();old='for(unsigned i=0;i<9;++i)if(memory[0x4000+i]!=board[i])return false;cycles+=clock;';assert raw.count(old)==1;raw=raw.replace(old,'if(fn!=stageOwner)for(unsigned i=0;i<9;++i)if(memory[0x4000+i]!=board[i])return false;cycles+=clock;');old=' if(mode=="renderer"){';assert raw.count(old)==1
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
import sys
sys.path.insert(0,'scripts')
from run_call_calibration import sha
files=[Path(__file__),w/'native.cpp',w/'focused-final.cpp',w/'focused-final',*[Path('third_party/peddle/Peddle')/n for n in('Peddle.cpp','PeddleExec_cpp.h','PeddleDebugger.cpp','PeddleDisassembler.cpp','StrWriter.cpp')],Path('third_party/peddle/zeropage_peddle.cpp')]
for row in rows:
 name=row['name'];detail=w/('focused-'+name+'.jsonl');cases=[json.loads(l)for l in detail.read_text().splitlines()];assert len(cases)==81920 and all(c['case']==i and c['delta']==-81 and c['additional_hardware_peak']==c['after_hardware_peak']for i,c in enumerate(cases));row['result']['delta_range']=[-81,-81];assert row['result']['actual_raw_hardware_byte_differences']==0
 files.extend([detail,w/('focused-'+name+'.log'),w/('focused-'+name+'-diagnostics.log'),w/'prototype'/(name+'.plan'),*[Path(str(w/'applications'/('tictactoe_'+name+'-'+phase+'.prg'))+suffix)for phase in('before','after')for suffix in('','.asm','.labels','.zpmap.json')]])
(w/'focused-proof.json').write_text(json.dumps(dict(status='green',total_pairs=163840,rows=rows,method='Full actual current normal CLI drawCell functions; complete source call/parameter/raw CPU/flags/stack/writes/IO/finalRAM/ownreturn comparisons and extra decimal/status/SP inputs. Old actually redundant P-low stores alone have opcode/address/actualequalvalue checks and separate counts, no CPU/read/memory substitution.81920pairs/app eachdelta-81; no new mode masks. Unrelated Board-argument oracle absent for this function only, allactual4000writes/finalbytes compare. Source D-clear ABI retained.',sha256={str(p):sha(p)for p in files}),indent=2)+'\n')
