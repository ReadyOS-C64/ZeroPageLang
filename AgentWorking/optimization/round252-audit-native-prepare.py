"""Actual Peddle execution with explicit eliminated hardware-spill correspondence."""
from pathlib import Path
import subprocess,json,sys
sys.path.insert(0,'scripts');from run_call_calibration import sha
w=Path('build/opt-after/round252');raw=Path('build/opt-after/round251/native.cpp').read_text()
def replace(old,new):
 global raw
 assert raw.count(old)==1,(old,raw.count(old));raw=raw.replace(old,new)
a=raw.index('  if(x.kind==0&&y.kind==0)');b=raw.index('\n }return true;',a);raw=raw[:a]+'''  if(x.kind!=y.kind||x.sp!=y.sp||x.callerSp!=y.callerSp)return false;'''+raw[b:]
replace('bool selectedCall()const{return !after&&op==0x20&&pc==removedCall&&word(pc+1)==functions[inlineFunction].first;}', '''struct Spill{unsigned push,forward,pop,store,target;};
 std::vector<Spill>spills;std::array<bool,65536>watched{};
 std::vector<uint64_t>spillPre;std::vector<Event>watchedReads;
 unsigned activeSpill=0,spillSp=0,spillA=0;
 uint64_t spillPops=0,spillStores=0,forwardStores=0;
 bool selectedCall()const{return false;}
 bool selectedSpill()const{if(after||op!=0x48)return false;for(const auto&s:spills)if(s.push==pc)return true;return false;}''')
replace('if(kind==0){++physicalBoundaries;if(!after&&id==inlineFunction&&!returns.empty()&&returns.back().pc==removedCall+2&&returns.back().target==f.first){kind=1;callerSp=returns.back().sp;}}','if(kind==0)++physicalBoundaries;')
replace('if(after&&reg.pc==inlineEntry)', 'if(reg.pc==inlineEntry)')
replace('if(after&&reg.pc==inlineDone)', 'if(reg.pc==inlineDone)')
replace('bool observe(){\n', '''bool observe(){
  for(unsigned id=0;id<spills.size();++id){const auto&s=spills[id];
   if((!after&&reg.pc==s.push)||(after&&reg.pc==s.forward)){
    spillPre.push_back(cpu());spillPre.push_back(memory[s.target]);
    if(after){++forwardStores;}else{if(activeSpill)return false;activeSpill=id+1;spillSp=reg.sp;spillA=reg.a;}
   }
   if(!after&&reg.pc==s.pop){if(activeSpill!=id+1||reg.sp!=((spillSp-1)&255)||memory[0x100+((reg.sp+1)&255)]!=spillA)return false;++spillPops;}
   if(!after&&reg.pc==s.store){if(activeSpill!=id+1||reg.sp!=spillSp||reg.a!=spillA)return false;++spillStores;activeSpill=0;}
  }
''')
replace('returns.clear();inlinePreCalls.clear();', 'returns.clear();spillPre.clear();watchedReads.clear();activeSpill=0;inlinePreCalls.clear();')
replace('if(!valid||oracleActive||inlineActive)return false;', 'if(!valid||oracleActive||inlineActive||activeSpill)return false;')
replace('if(audit&&privateScratch[at]){scratchReads.push_back({at,value});++scratchReadEvents;}', 'if(audit&&privateScratch[at]){scratchReads.push_back({at,value});++scratchReadEvents;}if(audit&&watched[at])watchedReads.push_back({at,value});')
replace('if(selectedCall()){lastRemoved[at-0x100]=true;++removedPayloadWrites;}', 'if(selectedSpill()){lastRemoved[at-0x100]=true;++removedPayloadWrites;}')
replace('else if(!(at>=0x100&&at<0x200&&selectedCall()))writes.push_back', 'else if(!(at>=0x100&&at<0x200&&selectedSpill()))writes.push_back')
replace(' std::vector<std::pair<unsigned,unsigned>>data;', ''' if(!(plan>>n)||n!=3)return 4;for(unsigned i=0;i<n;++i){Source::Spill s;if(!(plan>>s.push>>s.forward>>s.pop>>s.store>>s.target))return 4;a.spills.push_back(s);b.spills.push_back(s);}
 if(!(plan>>n)||n!=5)return 4;for(unsigned i=0;i<n;++i){unsigned at;if(!(plan>>at)||at>=65536)return 4;a.watched[at]=b.watched[at]=true;}
 std::vector<std::pair<unsigned,unsigned>>data;''')
replace('a.peak==b.peak&&', 'b.peak<=a.peak&&')
replace('a.formalReads==b.formalReads&&a.inlinePreCalls', 'a.formalReads==b.formalReads&&a.watchedReads==b.watchedReads&&a.spillPre==b.spillPre&&a.inlinePreCalls')
a=raw.index(' if(a.realCalls!=b.realCalls+b.inlineEntries');b=raw.index(' std::printf("{\\"status',a)
raw=raw[:a]+''' if(a.realCalls!=b.realCalls||a.inlineEntries!=b.inlineEntries||a.inlineExits!=b.inlineExits||a.inlineEntries!=a.inlineExits||a.physicalBoundaries!=b.physicalBoundaries||a.removedPayloadWrites!=a.spillPops||a.spillPops!=a.spillStores||a.spillStores!=b.forwardStores||b.removedPayloadWrites!=0)return 6;
 std::fprintf(stderr,"spill-proof removedPushWrites=%llu actualPops=%llu oldStores=%llu forwardedStores=%llu inlineCuts=%llu/%llu realCalls=%llu/%llu\\n",(unsigned long long)a.removedPayloadWrites,(unsigned long long)a.spillPops,(unsigned long long)a.spillStores,(unsigned long long)b.forwardStores,(unsigned long long)a.inlineEntries,(unsigned long long)b.inlineEntries,(unsigned long long)a.realCalls,(unsigned long long)b.realCalls);
'''+raw[b:]
# Add independent relation diagnostics to the existing complete-state failure.
replace('if(!equal){std::fprintf(stderr,"failure', 'if(!equal){std::fprintf(stderr,"spill witnesses pre=%u watchedReads=%u peak=%u/%u\\n",a.spillPre==b.spillPre,a.watchedReads==b.watchedReads,a.peak,b.peak);std::fprintf(stderr,"failure')
replace('<<a.peak<<",\\"p\\":"', '<<a.peak<<",\\"after_hardware_peak\\":"<<b.peak<<",\\"p\\":"')
(w/'native.cpp').write_text(raw)
cmd=['/usr/bin/clang++','-std=c++20','-O2','-Ithird_party/peddle',str(w/'native.cpp'),*[str(Path('third_party/peddle/Peddle')/p)for p in('Peddle.cpp','PeddleDebugger.cpp','PeddleDisassembler.cpp','StrWriter.cpp')],'-o',str(w/'native')];q=subprocess.run(cmd,capture_output=True,text=True);(w/'native-build.log').write_text(q.stdout+q.stderr);q.check_returncode()
(w/'native-build-evidence.json').write_text(json.dumps(dict(status='green',command=cmd,method='Both images already contain identical glyph inlining; actual physical and inline cuts compare FULL AXYP/SP/full typed formals, with exact actual inline precall state. Three independently byte-bound old PHA vs new STA pre-state cuts compare FULL AXYP/SP and old destination byte. Old actual PHA, actual PLA/SP/read value and old late STA are separately validated. Ordered ordinary writes/remaining raw HW writes/calls/typed glyph and pixel formal/local reads/final ordinary RAM/outerCPU remain equal. Only the actual old selected PHA writes are removed from a comparison-only HW shadow; CPU reads always use actual raw memory. Final raw HW differences require that exact removed write to be the last producer. No CPU, parameter, read or memory substitution. Hardware peak is measured on both sides and may decrease.',sha256={str(p):sha(p)for p in[Path(__file__),w/'native.cpp',w/'native',w/'native-build.log',Path('third_party/peddle/zeropage_peddle.cpp'),*[Path('third_party/peddle/Peddle')/p for p in('Peddle.cpp','PeddleExec_cpp.h','PeddleDebugger.cpp','PeddleDisassembler.cpp','StrWriter.cpp')]]}),indent=2)+'\n');print('Actual Peddle spill/native proof checker built',flush=True)
