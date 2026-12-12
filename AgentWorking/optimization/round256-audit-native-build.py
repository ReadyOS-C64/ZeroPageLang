"""Actual complete-source Peddle comparison; both phases already use R255 recurrences."""
import json,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from run_call_calibration import sha
w=Path('build/opt-after/round256');raw=Path('build/opt-after/round255/native.cpp').read_text()
def replace(old,new):
 global raw
 assert raw.count(old)==1,(old[:70],raw.count(old));raw=raw.replace(old,new)
replace('(x.p&~x.licensed)!=(y.p&~y.licensed)', 'x.p!=y.p')
replace('bool selectedEntry=(!after&&reg.pc==functions[roles[2]].first&& !returns.empty()&&returns.back().pc==stepCall+2)||(after&&reg.pc==stepEntry);', 'bool selectedEntry=reg.pc==stepEntry;')
replace('if(after)boundary(roles[2],false);','boundary(roles[2],false);')
replace('if(after&&reg.pc>=stepEntry&&reg.pc<stepEnd)boundary', 'if(reg.pc>=stepEntry&&reg.pc<stepEnd)boundary')
replace('if(!(after&&i==roles[2]&&inStep))boundary', 'if(!(i==roles[2]&&inStep))boundary')
replace('after&&target==stepEntry?', 'target==stepEntry?')
replace('if(inStep&&at>=cacheAt&&at<cacheAt+2){++stepWrites;ZeroPagePeddleMachine::write(at,value);return;}', 'if(inStep&&at>=cacheAt&&at<cacheAt+2){++stepWrites;}')
replace('bool hardwareEqual(const Source&b)const{return hardware==b.hardware;}', '''struct Packet{unsigned start,push,pop,end,newStart,newLoad,newEnd,source,literal;};
 std::vector<Packet>packets;std::vector<uint64_t>packetPre,packetPost;
 unsigned activePacket=0,packetSp=0,packetValue=0;uint64_t packetStarts=0,packetPops=0,packetLoads=0;
 bool selectedPush()const{if(after||op!=0x48)return false;for(const auto&s:packets)if(pc==s.push)return true;return false;}
 bool hardwareEqual(const Source&b)const{
  if(filteredHardware!=b.filteredHardware)return false;
  for(unsigned i=0;i<256;++i)if(memory[0x100+i]!=b.memory[0x100+i]&&(!lastRemoved[i]||b.lastRemoved[i]||b.memory[0x100+i]!=filteredHardware[i]))return false;
  return true;
 }''')
replace(' bool observe(){\n', ''' bool observe(){
  for(unsigned i=0;i<packets.size();++i){const auto&s=packets[i];
   if(reg.pc==(after?s.newStart:s.start)){
    if(activePacket)return false;activePacket=i+1;packetSp=reg.sp;packetValue=s.source?memory[s.source]:s.literal;
    packetPre.push_back(cpu());packetPre.push_back(packetValue);++packetStarts;
   }
   if(!after&&reg.pc==s.push){if(activePacket!=i+1||reg.a!=packetValue||reg.sp!=packetSp)return false;}
   if(!after&&reg.pc==s.pop){if(activePacket!=i+1||reg.sp!=((packetSp-1)&255)||memory[0x100+((reg.sp+1)&255)]!=packetValue)return false;++packetPops;}
   if(after&&reg.pc==s.newLoad){if(activePacket!=i+1||reg.sp!=packetSp||(s.source?memory[s.source]:s.literal)!=packetValue)return false;++packetLoads;}
   if(reg.pc==(after?s.newEnd:s.end)&&activePacket==i+1){
    if(activePacket!=i+1||reg.sp!=packetSp||reg.a!=packetValue)return false;
    packetPost.push_back(cpu());packetPost.push_back(word(0xfb));activePacket=0;
   }
  }
''')
replace('inlineActive=false;stepCacheEntries.clear();', 'inlineActive=false;activePacket=0;packetPre.clear();packetPost.clear();stepCacheEntries.clear();')
replace('if(!valid||inStep||oracleActive', 'if(!valid||activePacket||inStep||oracleActive')
replace('lastRemoved[at-0x100]=false;filteredHardware[at-0x100]=normalized;', 'if(selectedPush()){lastRemoved[at-0x100]=true;++removedPayloadWrites;}else{lastRemoved[at-0x100]=false;filteredHardware[at-0x100]=value;}')
replace('else if(!(at>=0x100&&at<0x200&&selectedCall()))writes.push_back', 'else if(!(at>=0x100&&at<0x200&&selectedPush()))writes.push_back')
replace('b.cacheAt=a.cacheAt;b.stepCall=a.stepCall;', 'b.cacheAt=a.cacheAt;b.stepCall=a.stepCall;a.stepEntry=b.stepEntry;a.stepEnd=b.stepEnd;')
replace('auto it=b.sites.find(b.stepCall);if(it==b.sites.end()||it->second.second!=b.functions[b.roles[2]].first)return 4;it->second.second=b.stepEntry;', 'auto it=b.sites.find(b.stepCall);if(it==b.sites.end()||it->second.second!=b.stepEntry)return 4;')
replace(' std::vector<std::pair<unsigned,unsigned>>data;', ''' if(!(plan>>n)||n!=4)return 4;for(unsigned i=0;i<n;++i){Source::Packet p;if(!(plan>>p.start>>p.push>>p.pop>>p.end>>p.newStart>>p.newLoad>>p.newEnd>>p.source>>p.literal))return 4;a.packets.push_back(p);b.packets.push_back(p);}
 std::vector<std::pair<unsigned,unsigned>>data;''')
replace('a.peak==b.peak&&', 'b.peak<=a.peak&&a.packetPre==b.packetPre&&a.packetPost==b.packetPost&&a.formalReads==b.formalReads&&a.inlinePreCalls==b.inlinePreCalls&&')
# Both real algorithms/cache writes are identical now: require exact ordered
# writes rather than inheriting the previous changed-cache-write exemption.
replace('if(a.realCalls!=b.realCalls||', 'if(a.packetStarts!=b.packetStarts||a.packetStarts!=a.packetPops||a.packetStarts!=b.packetLoads||a.removedPayloadWrites!=a.packetStarts||b.removedPayloadWrites||a.stepWrites!=b.stepWrites)return 6;\n if(a.realCalls!=b.realCalls||')
replace(' std::printf("{\\"status', ''' std::fprintf(stderr,"schedule starts=%llu/%llu pops=%llu loads=%llu removedPushes=%llu/%llu\\n",(unsigned long long)a.packetStarts,(unsigned long long)b.packetStarts,(unsigned long long)a.packetPops,(unsigned long long)b.packetLoads,(unsigned long long)a.removedPayloadWrites,(unsigned long long)b.removedPayloadWrites);
 std::printf("{\\"status''')
replace('if(!equal){std::fprintf(stderr,"failure', 'if(!equal){std::fprintf(stderr,"packet raw pre=%u post=%u active=%u/%u peak=%u/%u\\n",a.packetPre==b.packetPre,a.packetPost==b.packetPost,a.activePacket,b.activePacket,a.peak,b.peak);std::fprintf(stderr,"failure')
replace('<<a.peak<<",\\"p\\":"', '<<a.peak<<",\\"after_hardware_peak\\":"<<b.peak<<",\\"p\\":"')
(w/'native.cpp').write_text(raw)
cmd=['/usr/bin/clang++','-std=c++20','-O2','-Ithird_party/peddle',str(w/'native.cpp'),*[str(Path('third_party/peddle/Peddle')/p)for p in('Peddle.cpp','PeddleDebugger.cpp','PeddleDisassembler.cpp','StrWriter.cpp')],'-o',str(w/'native')];q=subprocess.run(cmd,capture_output=True,text=True);(w/'native-build.log').write_text(q.stdout+q.stderr);q.check_returncode()
(w/'native-build-evidence.json').write_text(json.dumps(dict(status='green',command=cmd,method='Both phases already use R255 mask/word recurrence algorithms. Compare ALL actual source/call/inline cuts including full RAW flags, full typed parameters, actual ordinary writes including identical cache writes, scratch/IO/typed reads, real JSR ownPC+2/SP/RTS, final RAM/outerCPU. Four independently byte-bound delayed-LDA packets compare raw wholeCPU/SP/value prestate and poststate, actual oldPHA/PLA SP/value and actual new delayed load, retained ordered writes. Only old selected push writes omitted from comparison-only HW journal/shadow; raw CPU reads never use shadow and every raw final HW difference requires exact selected-push last-producer provenance. HW peak measured both sides.',sha256={str(p):sha(p)for p in[Path(__file__),w/'native.cpp',w/'native',*[Path('third_party/peddle/Peddle')/p for p in('Peddle.cpp','PeddleExec_cpp.h','PeddleDebugger.cpp','PeddleDisassembler.cpp','StrWriter.cpp')]]}),indent=2)+'\n')
print('Actual current-source Peddle checker built,raw C/V and cache write equality restored',flush=True)
