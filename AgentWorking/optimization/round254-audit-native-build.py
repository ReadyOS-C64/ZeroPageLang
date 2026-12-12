from pathlib import Path
import subprocess,json,sys
sys.path.insert(0,'scripts');from run_call_calibration import sha
w=Path('build/opt-after/round254');raw=Path('build/opt-after/round251/native.cpp').read_text()
def replace(old,new):
 global raw
 assert raw.count(old)==1,(old[:70],raw.count(old));raw=raw.replace(old,new)
replace('#include <cstdio>','#include <cstdio>\n#include <map>\n#include <deque>')
a=raw.index('  if(x.id!=y.id');b=raw.index('\n }return true;',a)
raw=raw[:a]+'''  if(x.id!=y.id||x.exit!=y.exit||x.kind!=y.kind||x.sp!=y.sp||x.callerSp!=y.callerSp||x.x!=y.x||x.y!=y.y||x.params!=y.params)return false;
  if(x.kind==2&&x.exit){if((x.a!=0)!=bool(y.p&1)||(x.p&0x7c)!=(y.p&0x7c))return false;}
  else if(x.a!=y.a||x.p!=y.p)return false;'''+raw[b:]
a=raw.index(' bool selectedCall()');b=raw.index(' uint64_t scratchWriteEvents',a)
raw=raw[:a]+''' unsigned initialize=0,ready=0,maskLo=0,maskHi=0,expectedMask=0,iteration=0,inlineA=0;
 bool maskActive=false;
 uint64_t maskStarts=0,maskConsumes=0,maskWrites=0;
 std::map<unsigned,std::pair<unsigned,unsigned>>sites;
 std::deque<Event>maskExpected;
 bool selectedCall()const{return false;}
 bool hardwareEqual(const Source&b)const{return hardware==b.hardware;}
'''+raw[b:]
replace('if(kind==0){++physicalBoundaries;if(!after&&id==inlineFunction&&!returns.empty()&&returns.back().pc==removedCall+2&&returns.back().target==f.first){kind=1;callerSp=returns.back().sp;}}','if(kind==0)++physicalBoundaries;')
replace('if(after&&reg.pc==inlineEntry)', 'if(reg.pc==inlineEntry)')
replace('if(after&&reg.pc==inlineDone)', 'if(reg.pc==inlineDone)')
replace('inlineSp=reg.sp;++inlineEntries;', 'inlineSp=reg.sp;inlineA=reg.a;++inlineEntries;')
replace('bool observe(){\n','''bool observe(){
  if(after&&reg.pc==initialize){
   if(maskActive||!maskExpected.empty())return false;
   const auto&params=functions[inlineFunction].params;if(params.size()!=3)return false;
   unsigned cell=memory[params[0].first],selected=memory[params[1].first];
   expectedMask=cell==0?(selected?0x1ff:0):cell==1?0x155:0x1ef;
   maskActive=true;iteration=0;++maskStarts;
   maskExpected.push_back({maskHi,0});maskExpected.push_back({maskLo,expectedMask&255});
   if(expectedMask>>8)maskExpected.push_back({maskHi,expectedMask>>8});
  }
  if(after&&reg.pc==ready){
   if(!maskActive||!maskExpected.empty()||word(maskLo)!=(expectedMask>>iteration))return false;
   if(iteration==9){if(word(maskLo))return false;maskActive=false;}
  }
  if(after&&reg.pc==inlineEntry){
   if(!maskActive||iteration>=9||!maskExpected.empty()||word(maskLo)!=(expectedMask>>iteration)||memory[functions[inlineFunction].params[2].first]!=iteration)return false;
   unsigned value=word(maskLo);maskExpected.push_back({maskHi,value>>8});maskExpected.push_back({maskHi,value>>9});
   maskExpected.push_back({maskLo,value&255});maskExpected.push_back({maskLo,(value>>1)&255});
  }
  if(after&&reg.pc==inlineDone){
   if(!maskActive||!maskExpected.empty()||reg.a!=inlineA||bool(getP()&1)!=bool((expectedMask>>iteration)&1)||word(maskLo)!=(expectedMask>>(iteration+1)))return false;
   ++iteration;++maskConsumes;
  }
''')
replace('inlineActive=false;lastRemoved.fill(false);','inlineActive=false;lastRemoved.fill(false);maskActive=false;maskExpected.clear();')
replace('if(!valid||oracleActive||inlineActive)return false;', 'if(!valid||oracleActive||inlineActive||maskActive||!maskExpected.empty())return false;')
replace('if(op==0x20){if(selectedCall())inlinePreCalls.push_back(cpu());unsigned target=word(pc+1);','if(op==0x20){if(selectedCall())inlinePreCalls.push_back(cpu());unsigned target=word(pc+1);if(pc!=0x3000){auto it=sites.find(pc);if(it==sites.end()||it->second.second!=target)return false;}')
replace('if(code[at])valid=false;unsigned normalized=value;', '''if(code[at])valid=false;
   if(after&&(at==maskLo||at==maskHi)){
    if(maskExpected.empty()||maskExpected.front()!=Event{unsigned(at),unsigned(value)})valid=false;
    else maskExpected.pop_front();++maskWrites;ZeroPagePeddleMachine::write(at,value);return;
   }
   unsigned normalized=value;''')
replace('normalized=value;++hardwarePayloads;', '''unsigned site=0;if(pc!=0x3000){auto it=sites.find(pc);if(it==sites.end())valid=false;else site=it->second.first;}
    normalized=0x10000000+2*site+byte;++hardwarePayloads;''')
replace('if(selectedCall()){lastRemoved[at-0x100]=true;++removedPayloadWrites;}\n    else{lastRemoved[at-0x100]=false;filteredHardware[at-0x100]=value;}','lastRemoved[at-0x100]=false;filteredHardware[at-0x100]=normalized;')
replace('b.removedCall=a.removedCall;b.inlineFunction=a.inlineFunction;b.inlineEntry=a.inlineEntry;b.inlineDone=a.inlineDone;b.after=true;', '''b.removedCall=a.removedCall;b.inlineFunction=a.inlineFunction;b.after=true;
 if(!(plan>>b.inlineEntry>>b.inlineDone>>b.initialize>>b.ready>>b.maskLo>>b.maskHi)||b.maskHi!=b.maskLo+1)return 4;
 a.code[b.maskLo]=b.code[b.maskLo]=a.code[b.maskHi]=b.code[b.maskHi]=false;
 if(!(plan>>n))return 4;for(unsigned i=0;i<n;++i){unsigned x,y,id,target;if(!(plan>>x>>y>>id>>target)||!a.sites.emplace(x,std::pair{id,target}).second||!b.sites.emplace(y,std::pair{id,target}).second)return 4;}''')
replace('a.formalReads==b.formalReads&&','')
a=raw.index(' if(a.realCalls!=b.realCalls+b.inlineEntries');b=raw.index(' std::printf("{\\"status',a)
raw=raw[:a]+''' if(a.realCalls!=b.realCalls||a.inlineEntries!=b.inlineEntries||a.inlineExits!=b.inlineExits||a.inlineEntries!=a.inlineExits||a.physicalBoundaries!=b.physicalBoundaries||b.maskConsumes!=b.inlineEntries||b.maskConsumes!=9*b.maskStarts||a.hardwarePayloads!=b.hardwarePayloads)return 6;
 std::fprintf(stderr,"mask-proof starts=%llu consumed=%llu writes=%llu inline=%llu/%llu realJSRs=%llu/%llu ownPayload=%llu/%llu\\n",(unsigned long long)b.maskStarts,(unsigned long long)b.maskConsumes,(unsigned long long)b.maskWrites,(unsigned long long)a.inlineEntries,(unsigned long long)b.inlineEntries,(unsigned long long)a.realCalls,(unsigned long long)b.realCalls,(unsigned long long)a.hardwarePayloads,(unsigned long long)b.hardwarePayloads);
'''+raw[b:]
replace('}else if(mode=="startup"){', '}else if(mode=="adverse"){board.fill(1);if(!check(3,{1,0,0},0x20,241,false,{},1)||!check(1,{0x4000,0},0x20,241,false,{}))return 5;}else if(mode=="startup"){')
(w/'native.cpp').write_text(raw)
cmd=['/usr/bin/clang++','-std=c++20','-O2','-Ithird_party/peddle',str(w/'native.cpp'),*[str(Path('third_party/peddle/Peddle')/p)for p in('Peddle.cpp','PeddleDebugger.cpp','PeddleDisassembler.cpp','StrWriter.cpp')],'-o',str(w/'native')];q=subprocess.run(cmd,capture_output=True,text=True);(w/'native-build.log').write_text(q.stdout+q.stderr);q.check_returncode();print('actual native mask/source-state checker built',flush=True)
(w/'native-build-evidence.json').write_text(json.dumps(dict(status='green',command=cmd,sha256={str(p):sha(p)for p in[w/'native.cpp',w/'native',Path(__file__),*[Path('third_party/peddle/Peddle')/p for p in('Peddle.cpp','PeddleExec_cpp.h','PeddleDebugger.cpp','PeddleDisassembler.cpp','StrWriter.cpp')]]}),indent=2)+'\n')
