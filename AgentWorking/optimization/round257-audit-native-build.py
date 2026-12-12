"""Current complete original-source Peddle correspondence with exact scratch-write provenance."""
import json,subprocess,sys
from pathlib import Path
sys.path.insert(0,'scripts');from run_call_calibration import sha
w=Path('build/opt-after/round257');raw=Path('build/opt-after/round256/native.cpp').read_text()
def replace(a,b):
 global raw
 assert raw.count(a)==1,(a[:90],raw.count(a));raw=raw.replace(a,b)
replace('std::vector<Packet>packets;', '''unsigned stageAt=0,stageOffset=0,stageOwner=0,stageBody=0,stageCounter=0,stageTrip=0,stageIndex=0,stageByte=0;bool stageActive=false;
 uint64_t stageGroups=0,stageWrites=0;std::vector<unsigned>stagePre;std::map<unsigned,unsigned>stageSites;
 std::vector<Packet>packets;''')
replace(' bool observe(){\n', ''' bool observe(){
  if(reg.pc==stageBody){unsigned index=memory[stageCounter];
   if(index==0){if(stageActive)return false;stageActive=true;stageIndex=0;stageByte=0;++stageGroups;stagePre.push_back(word(stageAt));}
   if(!stageActive||index!=stageIndex||stageByte||stageIndex>=stageTrip)return false;++stageIndex;
  }
  if(reg.pc>=functions[stageOwner].first&&reg.pc<functions[stageOwner].end&&memory[reg.pc]==0x60){
   if(!stageActive||stageIndex!=stageTrip||memory[stageCounter]!=stageTrip||stageByte||word(stageAt)!=word(stageOffset))return false;stageActive=false;
  }
''')
replace('inlineActive=false;activePacket=0;', 'inlineActive=false;stageActive=false;stagePre.clear();stageIndex=stageByte=0;activePacket=0;')
replace('if(!valid||activePacket||inStep', 'if(!valid||stageActive||activePacket||inStep')
replace('if(audit&&at>=0xd000)', 'if(audit&&stageActive&&at>=stageAt&&at<stageAt+2)valid=false;\n if(audit&&at>=0xd000)')
replace('if(audit){if(code[at])valid=false;', '''if(audit){if(code[at])valid=false;
   if(stageActive&&at>=stageAt&&at<stageAt+2){
    unsigned byte=at-stageAt;auto site=stageSites.find(pc);
    if(site==stageSites.end()||site->second!=byte||byte!=stageByte||value!=memory[stageOffset+byte]||op!=(byte==0||after?0x8d:0x8e))valid=false;
    stageByte^=1;++stageWrites;ZeroPagePeddleMachine::write(at,value);return;
   }''')
replace('if(!(plan>>n)||n!=4)return 4;', 'if(!(plan>>n)||n!=0)return 4;')
replace(' std::vector<std::pair<unsigned,unsigned>>data;', ''' if(!(plan>>a.stageAt>>a.stageOffset>>a.stageOwner>>a.stageBody>>a.stageCounter>>a.stageTrip)||a.stageOwner>=a.functions.size()||a.stageTrip!=9)return 4;
 b.stageAt=a.stageAt;b.stageOffset=a.stageOffset;b.stageOwner=a.stageOwner;b.stageBody=a.stageBody;b.stageCounter=a.stageCounter;b.stageTrip=a.stageTrip;
 for(Source*s:{&a,&b}){if(!(plan>>n)||n!=(s==&a?8:2))return 4;for(unsigned i=0;i<n;++i){unsigned pc,byte;if(!(plan>>pc>>byte)||byte>1||!s->stageSites.emplace(pc,byte).second)return 4;}}
 std::vector<std::pair<unsigned,unsigned>>data;''')
replace('a.packetPre==b.packetPre&&', 'a.stagePre==b.stagePre&&a.packetPre==b.packetPre&&')
replace('if(a.packetStarts!=b.packetStarts||', 'if(a.stageGroups!=b.stageGroups||a.stageWrites!=36*a.stageGroups||b.stageWrites!=2*b.stageGroups)return 6;\n if(a.packetStarts!=b.packetStarts||')
replace(' std::printf("{\\"status', ''' std::fprintf(stderr,"stage groups=%llu/%llu writes=%llu/%llu\\n",(unsigned long long)a.stageGroups,(unsigned long long)b.stageGroups,(unsigned long long)a.stageWrites,(unsigned long long)b.stageWrites);
 std::printf("{\\"status''')
replace('if(!equal){std::fprintf(stderr,"packet raw', 'if(!equal){std::fprintf(stderr,"stage pre=%u active=%u/%u index=%u/%u writes=%llu/%llu\\n",a.stagePre==b.stagePre,a.stageActive,b.stageActive,a.stageIndex,b.stageIndex,(unsigned long long)a.stageWrites,(unsigned long long)b.stageWrites);std::fprintf(stderr,"packet raw')
(w/'native.cpp').write_text(raw);cmd=['/usr/bin/clang++','-std=c++20','-O2','-Ithird_party/peddle',str(w/'native.cpp'),*[str(Path('third_party/peddle/Peddle')/n)for n in('Peddle.cpp','PeddleDebugger.cpp','PeddleDisassembler.cpp','StrWriter.cpp')],'-o',str(w/'native')];q=subprocess.run(cmd,capture_output=True,text=True);(w/'native-build.log').write_text(q.stdout+q.stderr);q.check_returncode()
(w/'native-build-evidence.json').write_text(json.dumps(dict(status='green',command=cmd,method='Both phases already contain R255 recurrence and R256 store scheduling. Full RAW AXYP/SP/formal/call/inline cuts, every real ownPC+2/SP/RTS, ordinary/cache/HW writes/reads/final actual RAM/outerCPU compare. Only2compiler value bytes have licensed intermediate write differences during actual positive loop body through final publication. Every old8/new2actual write PC/opcode/byte order/value versus actual full source word validated, no scratch reads during interval, actual sequential loop index/trip/finalword checked. Before-loop/other scratch writes remain journaled, preword compared per actual invocation; final word restored before raw physical return. No comparison shadow drives CPU/source memory. HW is exact, no removed pushes/calls or borrowed C/V masks.',sha256={str(p):sha(p)for p in[Path(__file__),w/'native.cpp',w/'native',*[Path('third_party/peddle/Peddle')/n for n in('Peddle.cpp','PeddleExec_cpp.h','PeddleDebugger.cpp','PeddleDisassembler.cpp','StrWriter.cpp')]]}),indent=2)+'\n');print('Strict current source checker built; exact old8/new2scratch writer provenance and raw ABI/flags',flush=True)
