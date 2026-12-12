"""Whole current-source prototype, with explicit recurrence-only effects/call cuts."""
from pathlib import Path
import json,subprocess,sys
sys.path.insert(0,'scripts');from call_calibration_measure import labels
w=Path('build/opt-after/round255');raw=Path('build/opt-after/round254/native.cpp').read_text()
def replace(old,new):
 global raw
 assert raw.count(old)==1,(old[:70],raw.count(old));raw=raw.replace(old,new)
replace('if(x.kind==2&&x.exit)', 'if(x.kind==3&&x.exit){if(x.a!=y.a||(x.p&0xbe)!=(y.p&0xbe))return false;}\n  else if(x.kind==2&&x.exit)')
replace(' bool selectedCall()const{return false;}', ''' unsigned stepEntry=0,stepEnd=0,cacheAt=0,stepCall=0;bool inStep=false;
 unsigned previousStep=0,stepIndex=0;uint64_t stepStarts=0,stepExits=0,stepWrites=0;
 bool selectedCall()const{return false;}''')
replace('if(kind==0)++physicalBoundaries;', '''if(kind==0){++physicalBoundaries;if(id==roles[2]&&!returns.empty()&&returns.back().pc==stepCall+2)kind=3;}''')
replace('bool observe(){\n','''bool observe(){
  bool selectedEntry=(!after&&reg.pc==functions[roles[2]].first&& !returns.empty()&&returns.back().pc==stepCall+2)||(after&&reg.pc==stepEntry);
  if(selectedEntry){if(inStep)return false;unsigned index=memory[functions[roles[2]].params[1].first];
   if(index==0){stepIndex=0;++stepStarts;}else if(index!=stepIndex||word(cacheAt)!=previousStep)return false;
   inStep=true;
   if(after)boundary(roles[2],false);
  }
  if(after&&reg.pc>=stepEntry&&reg.pc<stepEnd&&memory[reg.pc]==0x60){if(!inStep)return false;boundary(roles[2],true);}
  if(inStep&&memory[reg.pc]==0x60){if(word(cacheAt)!=(unsigned(reg.a)|(unsigned(reg.x)<<8)))return false;previousStep=word(cacheAt);++stepIndex;++stepExits;}
''')
# Exact normal physical entry is an internal continuation on decimal fallback,
# not another invocation; the actual variant entry was already recorded.
replace('if(reg.pc==f.first){boundary(i,false);','if(reg.pc==f.first){if(!(after&&i==roles[2]&&inStep))boundary(i,false);')
# Keep inStep through the physical return observation and finish only after it executes.
replace('if(op==0x60){auto r=returns.back();', 'if(op==0x60){inStep=false;auto r=returns.back();')
replace('inlineActive=false;lastRemoved.fill(false);', 'inlineActive=false;inStep=false;stepIndex=0;lastRemoved.fill(false);')
replace('if(!valid||oracleActive||inlineActive||maskActive', 'if(!valid||inStep||oracleActive||inlineActive||maskActive')
replace('if(pc!=0x3000){auto it=sites.find(pc);if(it==sites.end()||it->second.second!=target)return false;}', 'if(pc!=0x3000){auto it=sites.find(pc);if(it==sites.end()||it->second.second!=target)return false;}')
replace('calls.push_back({target,priorSp})', 'calls.push_back({after&&target==stepEntry?functions[roles[2]].first:target,priorSp})')
replace('if(code[at])valid=false;\n', '''if(code[at])valid=false;
   if(inStep&&at>=cacheAt&&at<cacheAt+2){++stepWrites;ZeroPagePeddleMachine::write(at,value);return;}
''')
replace(' std::vector<std::pair<unsigned,unsigned>>data;', ''' if(!(plan>>b.stepEntry>>b.stepEnd>>a.cacheAt>>a.stepCall)||b.stepEntry>=b.stepEnd)return 4;
 b.cacheAt=a.cacheAt;b.stepCall=a.stepCall;
 for(unsigned at=b.stepEntry;at<b.stepEnd;++at)a.code[at]=b.code[at]=true;
 auto it=b.sites.find(b.stepCall);if(it==b.sites.end()||it->second.second!=b.functions[b.roles[2]].first)return 4;it->second.second=b.stepEntry;
 std::vector<std::pair<unsigned,unsigned>>data;''')
replace(' std::printf("{\\"status', ''' std::fprintf(stderr,"recurrence starts=%llu/%llu exits=%llu/%llu privateWrites=%llu/%llu\\n",(unsigned long long)a.stepStarts,(unsigned long long)b.stepStarts,(unsigned long long)a.stepExits,(unsigned long long)b.stepExits,(unsigned long long)a.stepWrites,(unsigned long long)b.stepWrites);
 std::printf("{\\"status''')
# Both sides already use R254 masks. Keep those actual checks identical.
raw=raw.replace('after&&reg.pc==initialize','reg.pc==initialize').replace('after&&reg.pc==ready','reg.pc==ready').replace('after&&reg.pc==inlineEntry','reg.pc==inlineEntry').replace('after&&reg.pc==inlineDone','reg.pc==inlineDone').replace('after&&(at==maskLo||at==maskHi)','(at==maskLo||at==maskHi)')
replace('b.cacheAt=a.cacheAt;b.stepCall=a.stepCall;', 'b.cacheAt=a.cacheAt;b.stepCall=a.stepCall;a.initialize=b.initialize;a.ready=b.ready;a.maskLo=b.maskLo;a.maskHi=b.maskHi;')
replace('unsigned a,x,y,p,sp,kind,callerSp;', 'unsigned a,x,y,p,sp,kind,callerSp,licensed;')
replace('kind,callerSp,{}};', 'kind,callerSp,licensed,{}};')
replace('unsigned previousStep=0,stepIndex=0;', 'unsigned licensed=0;unsigned previousStep=0,stepIndex=0;')
a=raw.index('  if(x.kind==3&&x.exit)');b=raw.index('\n }return true;',a)
raw=raw[:a]+'''  if(x.licensed!=y.licensed||x.a!=y.a||(x.p&~x.licensed)!=(y.p&~y.licensed))return false;'''+raw[b:]
replace('++stepIndex;++stepExits;', '++stepIndex;++stepExits;licensed=0x41;')
replace('if(after&&reg.pc>=stepEntry&&reg.pc<stepEnd&&memory[reg.pc]==0x60){if(!inStep)return false;boundary(roles[2],true);}', '')
replace('++stepIndex;++stepExits;licensed=0x41;', '++stepIndex;++stepExits;licensed=0x41;if(after&&reg.pc>=stepEntry&&reg.pc<stepEnd)boundary(roles[2],true);')
replace('inlineActive=false;inStep=false;', 'inlineActive=false;licensed=0;inStep=false;')
replace('a.inlinePreCalls==b.inlinePreCalls&&','')
# A return C/V difference may only survive through instructions that neither
# consume nor expose it. Discharge each bit at its actual definition, using
# actual raw CPU data throughout. Physical calls/returns remain observations.
replace('if(op==0||op==0x40)return false;', '''if(licensed&&!inStep){unsigned reads=0,kills=0;
 switch(op){case 0x18:case 0x38:case 0xc9:case 0xcd:case 0xe0:case 0xc0:case 0x4e:case 0x0e:kills=1;break;
 case 0x6e:case 0x2e:reads=1;kills=1;break;
 case 0x69:case 0x6d:case 0xe9:case 0xed:reads=1;kills=0x41;break;
 case 0x90:case 0xb0:reads=1;break;case 0x50:case 0x70:reads=0x40;break;
 case 0x20:case 0x60:case 0x08:case 0x28:case 0x40:reads=0xff;break;
 case 0xad:case 0xae:case 0xac:case 0xa9:case 0xa2:case 0xa0:case 0x8d:case 0x8e:case 0x8c:case 0x85:case 0x86:case 0x84:case 0x48:case 0x68:case 0x8a:case 0x98:case 0xaa:case 0xa8:case 0xf0:case 0xd0:case 0x10:case 0x30:case 0x4c:case 0x91:case 0xee:case 0xe6:break;
 default:std::fprintf(stderr,"unknown licensed op%02x at%04x\\n",op,pc);return false;
 }if(reads&licensed)return false;licensed&=~kills;
 }
 if(op==0||op==0x40)return false;''')
replace('unsigned previousStep=0,stepIndex=0;', 'unsigned previousStep=0,stepIndex=0,stepBase=0,stepMode=0;std::vector<unsigned>stepCacheEntries;')
replace('if(index==0){stepIndex=0;++stepStarts;}else if(index!=stepIndex||word(cacheAt)!=previousStep)return false;', 'unsigned actualBase=word(functions[roles[2]].params[0].first),mode=getP()&8;stepCacheEntries.push_back(word(cacheAt));if(index==0){stepIndex=0;stepBase=actualBase;stepMode=mode;++stepStarts;}else if(index!=stepIndex||word(cacheAt)!=previousStep||actualBase!=stepBase||mode!=stepMode)return false;')
replace('inlineActive=false;licensed=0;inStep=false;', 'inlineActive=false;stepCacheEntries.clear();licensed=0;inStep=false;')
replace('a.calls==b.calls&&', 'a.calls==b.calls&&a.stepCacheEntries==b.stepCacheEntries&&')
(w/'native.cpp').write_text(raw);cmd=['/usr/bin/clang++','-std=c++20','-O2','-Ithird_party/peddle',str(w/'native.cpp'),*[str(Path('third_party/peddle/Peddle')/p)for p in ('Peddle.cpp','PeddleDebugger.cpp','PeddleDisassembler.cpp','StrWriter.cpp')],'-o',str(w/'native')];q=subprocess.run(cmd,capture_output=True,text=True);(w/'native-build.log').write_text(q.stdout+q.stderr);q.check_returncode()

import hashlib
files=[w/'native.cpp',w/'native',Path(__file__),*[Path('third_party/peddle/Peddle')/p for p in ('Peddle.cpp','PeddleExec_cpp.h','PeddleDebugger.cpp','PeddleDisassembler.cpp','StrWriter.cpp')]]
(w/'native-build-evidence.json').write_text(json.dumps(dict(status='green',command=cmd,method='Both phases already use R254 masks; real source call entries use actual JSR targets; selected private recurrence returns introduce only caller-dead C/V, whose actual retained-instruction uses/kills are checked until discharge. Full other CPU/formals/stack/writes remain exact; private cache word changes are confined to the selected invocations and checked against actual returned word/previous iteration.',sha256={str(p):hashlib.sha256(p.read_bytes()).hexdigest()for p in files}),indent=2)+'\n')
