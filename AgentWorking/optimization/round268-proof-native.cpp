#include "zeropage_peddle.cpp"
#include <array>
#include <vector>
#include <fstream>
#include <cstdio>
#include <algorithm>
bool report(unsigned line){std::fprintf(stderr,"native validation failed at line%u\n",line);return false;}
struct Ins {unsigned id,pc[2],length,owner;};
struct Fn {unsigned pc[2],fp,sp;std::vector<std::array<unsigned,3>>params;};
struct Data {unsigned at[2],size;};
struct Event {unsigned at,value,kind,site,serial;bool operator==(const Event&)const=default;};
struct Producer {unsigned kind=0,site=0,serial=0,pc=0,byte=0;};
struct Marker {unsigned pc[2],id,byte,reg;};
struct Packet {unsigned start[2],end[2],stores,low[2],high[2];};
struct Plan {unsigned base,end,zpSP,zpFP,main,benchmark,outputs;std::vector<Ins>instructions;std::vector<Fn>functions;std::vector<Data>objects;std::vector<Marker>markers;std::vector<Packet>packets;std::array<std::array<int,65536>,2>instruction{},data{};};
class Machine:public ZeroPagePeddleMachine {
public:
 Plan*p=nullptr;unsigned phase=0,origin=0,limit=0,pc=0,op=0,priorSP=0,priorA=0,priorP=0,site=0,serial=0,hw=0,initialSP=0,peak=0;bool valid=true,audit=false;
 std::array<unsigned char,65536>initial{};std::array<Producer,256>last{};std::vector<unsigned>expectedReads;unsigned readIndex=0;
 std::vector<Event>writes,reads,io;struct Return{unsigned pc,sp,site,serial;};std::vector<Return>returns;
 uint64_t realCalls=0,payloadBytes=0,sourceCuts=0,formalBytes=0,seen=0;
 bool load(const char*path){std::ifstream f(path,std::ios::binary);std::vector<unsigned char>b((std::istreambuf_iterator<char>(f)),{});if(b.size()<3)return report(__LINE__);origin=b[0]|unsigned(b[1])<<8;limit=origin+b.size()-2;if(origin!=0x801||limit>=0x3000)return report(__LINE__);for(unsigned i=0;i<65536;++i)initial[i]=(i*29)^(i>>8)^0x73;std::copy(b.begin()+2,b.end(),initial.begin()+origin);initial[0]=0x2f;initial[1]=0x37;return true;}
 unsigned word(unsigned at)const{return memory[at]|unsigned(memory[(at+1)&65535])<<8;}
 unsigned stack(unsigned sp)const{return memory[0x100+((sp+1)&255)]|unsigned(memory[0x100+((sp+2)&255)])<<8;}
 uint64_t cpu()const{return reg.a|(uint64_t(reg.x)<<8)|(uint64_t(reg.y)<<16)|(uint64_t(getP())<<24)|(uint64_t(reg.sp)<<32);}
 unsigned canonical(unsigned at){if(at>=origin&&at<limit){int value=p->data[phase][at];if(value<0){valid=false;return at;}return unsigned(value);}return at;}
 void resetRun(const std::array<unsigned,4>&inputs,unsigned flags,unsigned sp){
  audit=false;std::memcpy(memory,initial.data(),65536);resetCpu();clock=0;valid=true;returns.clear();last.fill({});serial=peak=0;initialSP=sp;pc=op=0;
  for(unsigned i=0;i<4;++i)memory[0xc100+i]=inputs[i];
  const auto&f=p->functions[p->main];memory[0x3000]=0x20;memory[0x3001]=f.pc[phase];memory[0x3002]=f.pc[phase]>>8;memory[0x3003]=0x60;
  memory[0x100+((sp+1)&255)]=0xff;memory[0x100+((sp+2)&255)]=0xcd;
  reg.a=flags^0x56;reg.x=0x9b;reg.y=flags^0xa7;reg.sp=sp;setP(flags);setPc(0x3000);returns.push_back({0xcdff,(sp+2)&255,0,0});
 }
 unsigned identity(unsigned at)const{if(at==0x3000||at==0x3003||at==0xce00)return 0x70000000+at;int id=p->instruction[phase][at];return id<0?0:1+p->instructions[id].id;}
 unsigned owner(unsigned at)const{int index=p->instruction[phase][at];return index<0?p->functions.size():p->instructions[index].owner;}
 void expectRead(unsigned at){expectedReads.push_back(at&65535);}
 bool prepareReads(){expectedReads.clear();readIndex=0;unsigned arg=memory[(pc+1)&65535];unsigned absolute=word(pc+1);switch(op){
  case 0xa5:case 0xa6:case 0xa4:case 0x65:case 0xe5:case 0x25:case 0x05:case 0x45:case 0xc5:case 0xe4:case 0xc4:case 0x24:case 0x06:case 0x46:case 0x26:case 0x66:case 0xe6:case 0xc6:expectRead(arg);break;
  case 0xb5:case 0xb4:case 0x75:case 0xf5:case 0x35:case 0x15:case 0x55:case 0xd5:case 0x16:case 0x56:case 0x36:case 0x76:case 0xf6:case 0xd6:expectRead((arg+reg.x)&255);break;
  case 0xb6:expectRead((arg+reg.y)&255);break;
  case 0xad:case 0xae:case 0xac:case 0x6d:case 0xed:case 0x2d:case 0x0d:case 0x4d:case 0xcd:case 0xec:case 0xcc:case 0x2c:case 0x0e:case 0x4e:case 0x2e:case 0x6e:case 0xee:case 0xce:expectRead(absolute);break;
  case 0xbd:case 0xbc:case 0x7d:case 0xfd:case 0x3d:case 0x1d:case 0x5d:case 0xdd:case 0x1e:case 0x5e:case 0x3e:case 0x7e:case 0xfe:case 0xde:expectRead(absolute+reg.x);break;
  case 0xb9:case 0xbe:case 0x79:case 0xf9:case 0x39:case 0x19:case 0x59:case 0xd9:expectRead(absolute+reg.y);break;
  case 0xb1:case 0x71:case 0xf1:case 0x31:case 0x11:case 0x51:case 0xd1:case 0x91:{expectRead(arg);expectRead((arg+1)&255);if(op!=0x91)expectRead((memory[arg]|unsigned(memory[(arg+1)&255])<<8)+reg.y);break;}
  default:break;
 }return true;}
 bool step(){
  writes.clear();reads.clear();io.clear();pc=reg.pc;op=memory[pc];site=identity(pc);if(!site)return report(__LINE__);priorSP=reg.sp;priorA=reg.a;priorP=getP();hw=0;prepareReads();
  if(op==0x20){unsigned target=word(pc+1);bool known=false;for(const auto&f:p->functions)if(target==f.pc[phase])known=true;if(!known)return report(__LINE__);returns.push_back({pc+2,priorSP,site,++serial});++realCalls;}
  if(op==0x60&&(returns.empty()||stack(priorSP)!=returns.back().pc))return report(__LINE__);
  if(op==0||op==0x40)return report(__LINE__);unsigned popped=memory[0x100+((priorSP+1)&255)];audit=true;stepInstruction();audit=false;
  if(op==0x20&&(hw!=2||reg.sp!=((priorSP-2)&255)||stack(reg.sp)!=pc+2))return report(__LINE__);
  if(op==0x48&&(hw!=1||reg.sp!=((priorSP-1)&255)))return report(__LINE__);
  if(op==0x68&&(reg.a!=popped||reg.sp!=((priorSP+1)&255)))return report(__LINE__);
  if(op==0x60){auto r=returns.back();if(reg.pc!=r.pc+1||reg.sp!=r.sp)return report(__LINE__);returns.pop_back();}

  if(reg.pc!=0xce00)peak=std::max(peak,(initialSP-unsigned(reg.sp))&255);
  return valid&&readIndex==expectedReads.size();
 }
protected:
 peddle::u8 read(peddle::u16 at)override{unsigned value=ZeroPagePeddleMachine::read(at);
  if(audit){if(at>=0xd000)io.push_back({at,value,0,0,0});if(readIndex<expectedReads.size()&&at==expectedReads[readIndex]){reads.push_back({canonical(at),value,0,0,0});++readIndex;}}
  return value;}
 void write(peddle::u16 at,peddle::u8 value)override{
  if(audit){Event event{at,value,0,0,0};if(at>=0x100&&at<0x200){Producer producer;
    if(op==0x20){unsigned byte=hw==0?1:0;if(hw>=2||at!=0x100+((priorSP-hw)&255)||value!=(((pc+2)>>(8*byte))&255))valid=false;producer={1,site,serial,pc,byte};event={at,byte,1,site,serial};++payloadBytes;}
    else if(op==0x48){if(hw||at!=0x100+priorSP||value!=priorA)valid=false;}
    else if(op==0x08){if(hw||at!=0x100+priorSP||value!=priorP)valid=false;}
    else valid=false;last[at-0x100]=producer;++hw;
   }else event.at=canonical(at);
   writes.push_back(event);

  }ZeroPagePeddleMachine::write(at,value);
 }
};
int main(int argc,char**argv){
 if(argc!=5)return 2;Plan p;for(auto&v:p.instruction)v.fill(-1);for(auto&v:p.data)v.fill(-1);std::ifstream plan(argv[3]);
 if(!(plan>>p.base>>p.end>>p.zpSP>>p.zpFP>>p.main>>p.benchmark>>p.outputs))return 4;unsigned n;
 if(!(plan>>n))return 4;for(unsigned i=0;i<n;++i){Ins v;if(!(plan>>v.id>>v.pc[0]>>v.pc[1]>>v.length>>v.owner))return 4;p.instructions.push_back(v);for(unsigned phase=0;phase<2;++phase){if(v.pc[phase]){if(p.instruction[phase][v.pc[phase]]>=0)return 4;p.instruction[phase][v.pc[phase]]=i;}}}
 if(!(plan>>n))return 4;for(unsigned i=0;i<n;++i){Data d;if(!(plan>>d.at[0]>>d.at[1]>>d.size))return 4;p.objects.push_back(d);for(unsigned j=0;j<d.size;++j)for(unsigned phase=0;phase<2;++phase){if(p.data[phase][d.at[phase]+j]>=0)return 4;p.data[phase][d.at[phase]+j]=d.at[0]+j;}}
 if(!(plan>>n)||n>=64)return 4;for(unsigned i=0;i<n;++i){Fn f;unsigned count;if(!(plan>>f.pc[0]>>f.pc[1]>>f.fp>>f.sp>>count))return 4;for(unsigned j=0;j<count;++j){std::array<unsigned,3>param;if(!(plan>>param[0]>>param[1]>>param[2]))return 4;f.params.push_back(param);}p.functions.push_back(f);}
 if(!(plan>>n))return 4;for(unsigned i=0;i<n;++i){Marker v;if(!(plan>>v.pc[0]>>v.pc[1]>>v.id>>v.byte>>v.reg)||v.reg>3)return 4;p.markers.push_back(v);}
 if(!(plan>>n)||n!=1)return 4;for(unsigned i=0;i<n;++i){Packet v;if(!(plan>>v.start[0]>>v.start[1]>>v.end[0]>>v.end[1]>>v.stores>>v.low[0]>>v.low[1]>>v.high[0]>>v.high[1])||!v.stores||v.stores>8)return 4;p.packets.push_back(v);}
 Machine a,b;a.phase=0;b.phase=1;a.p=b.p=&p;if(!a.load(argv[1])||!b.load(argv[2]))return 3;
 uint64_t pairs=0,steps=0,oldCycles=0,newCycles=0,regressions=0,hardwareDifferences=0,packetsExecuted=0,sourceValues=0;int64_t worst=0;unsigned peakA=0,peakB=0,softHighA=0,softHighB=0;
 auto cut=[&](unsigned fn,bool entry){const auto&f=p.functions[fn];++a.sourceCuts;++b.sourceCuts;a.seen|=uint64_t(1)<<fn;b.seen|=uint64_t(1)<<fn;
  if(!(entry&&fn==p.main))for(Machine*m:{&a,&b})if(m->word(p.zpFP)!=f.fp||m->word(p.zpSP)!=f.sp){std::fprintf(stderr,"source ABI fn%u FP%04x expected%04x SP%04x expected%04x\n",fn,m->word(p.zpFP),f.fp,m->word(p.zpSP),f.sp);return report(__LINE__);}
  for(const auto&param:f.params)for(unsigned j=0;j<param[2];++j){if(a.memory[param[0]+j]!=b.memory[param[1]+j])return report(__LINE__);++a.formalBytes;++b.formalBytes;}return true;};
 auto check=[&](const std::array<unsigned,4>&input,unsigned calls,const std::array<unsigned,2>&expected,unsigned flags,unsigned sp){
  a.resetRun(input,flags,sp);b.resetRun(input,flags,sp);unsigned count=0;unsigned packetCount=0;std::array<bool,4>writtenA{},writtenB{};std::array<uint64_t,2>benchStart{},benchCycles{};std::array<unsigned,2>benchReturn{},benchSP{};unsigned softA=0,softB=0;
  while(count++<1000000){
   for(const auto&packet:p.packets)if(a.reg.pc==packet.start[0]){
    if(b.reg.pc!=packet.start[1]||a.cpu()!=b.cpu())return report(__LINE__);
    unsigned low=a.reg.a,high=a.reg.x,oldY=a.reg.y,flags=a.getP(),oldSP=a.reg.sp,lastLiteral=0;
    for(unsigned ph=0;ph<2;++ph){Machine&m=ph?b:a;if(m.memory[packet.low[ph]]!=low||m.memory[packet.high[ph]]!=high)return report(__LINE__);}
    // Execute the actual LDA/STA vs LDY/STY cleanup with exactly equal bus writes.
    for(unsigned k=0;k<packet.stores;++k){
     if(a.memory[a.reg.pc]!=0xa9||b.memory[b.reg.pc]!=0xa0||a.memory[a.reg.pc+1]!=b.memory[b.reg.pc+1])return report(__LINE__);lastLiteral=a.memory[a.reg.pc+1];
     if(!a.step()||!b.step()||!a.reads.empty()||!b.reads.empty()||!a.writes.empty()||!b.writes.empty()||!a.io.empty()||!b.io.empty()||a.reg.a!=lastLiteral||b.reg.y!=lastLiteral)return report(__LINE__);
     unsigned oa=a.memory[a.reg.pc],ob=b.memory[b.reg.pc];if(!((oa==0x85&&ob==0x84)||(oa==0x8d&&ob==0x8c)))return report(__LINE__);
     unsigned aa=oa==0x85?a.memory[a.reg.pc+1]:a.word(a.reg.pc+1),ab=ob==0x84?b.memory[b.reg.pc+1]:b.word(b.reg.pc+1);if(aa!=ab||!((aa>=p.base&&aa<p.end)||(aa>=p.zpSP&&aa<p.zpSP+2)||(aa>=p.zpFP&&aa<p.zpFP+2)))return report(__LINE__);
     if(!a.step()||!b.step()||a.writes!=b.writes||a.writes!=std::vector<Event>{{aa,lastLiteral,0,0,0}}||!a.reads.empty()||!b.reads.empty()||!a.io.empty()||!b.io.empty())return report(__LINE__);
    }
    for(unsigned byte=0;byte<2;++byte){unsigned at=byte?packet.high[0]:packet.low[0],value=byte?high:low;if(a.memory[a.reg.pc]!=(byte?0xae:0xad)||a.word(a.reg.pc+1)!=at)return report(__LINE__);if(!a.step()||a.reads!=std::vector<Event>{{a.canonical(at),value,0,0,0}}||!a.writes.empty()||!a.io.empty())return report(__LINE__);}
    auto exactCPU=[&](unsigned y,unsigned nz){unsigned status=(flags&0x7d)|(nz?0:2)|(nz&0x80);return uint64_t(low)|(uint64_t(high)<<8)|(uint64_t(y)<<16)|(uint64_t(status)<<24)|(uint64_t(oldSP)<<32);};
    if(a.reg.pc!=packet.end[0]||b.reg.pc!=packet.end[1]||a.cpu()!=exactCPU(oldY,high)||b.cpu()!=exactCPU(lastLiteral,lastLiteral))return report(__LINE__);
    for(const auto&m:p.markers)if(a.reg.pc==m.pc[0]){if(b.reg.pc!=m.pc[1]||m.reg>1)return report(__LINE__);unsigned x=m.reg?a.reg.x:a.reg.a,y=m.reg?b.reg.x:b.reg.a;if(x!=y)return report(__LINE__);++sourceValues;}
    // Three real common instructions: CLC; ADC #imm/abs (kills NZ); TAY
    // (kills Y). No branch, Y/NZ input, call or memory write is permitted.
    for(unsigned tail=0;tail<3;++tail){
     unsigned op=a.memory[a.reg.pc];if(op!=b.memory[b.reg.pc]||a.identity(a.reg.pc)!=b.identity(b.reg.pc)||(tail==0?op!=0x18:tail==1?(op!=0x69&&op!=0x6d):op!=0xa8))return report(__LINE__);
     if(!a.step()||!b.step()||a.reads!=b.reads||a.writes!=b.writes||!a.writes.empty()||!a.io.empty()||!b.io.empty()||a.reg.a!=b.reg.a||a.reg.x!=b.reg.x||a.reg.sp!=b.reg.sp)return report(__LINE__);
     if(tail>=1&&a.getP()!=b.getP())return report(__LINE__);
     if(tail==2&&a.cpu()!=b.cpu())return report(__LINE__);
    }
    ++packetCount;++packetsExecuted;
   }
   if(a.identity(a.reg.pc)!=b.identity(b.reg.pc)||a.cpu()!=b.cpu()||a.memory[a.reg.pc]!=b.memory[b.reg.pc]){std::fprintf(stderr,"pre case%llu step%u pc%04x/%04x CPU%u map%u\n",(unsigned long long)pairs,count,a.reg.pc,b.reg.pc,a.cpu()==b.cpu(),a.identity(a.reg.pc)==b.identity(b.reg.pc));return report(__LINE__);}
   if(a.reg.pc==0xce00){if(b.reg.pc!=0xce00||!a.returns.empty()||!b.returns.empty()||a.reg.sp!=((sp+2)&255))return report(__LINE__);break;}
   unsigned owner=a.owner(a.reg.pc);bool entry=false;for(unsigned fn=0;fn<p.functions.size();++fn)if(a.reg.pc==p.functions[fn].pc[0]){if(!cut(fn,true))return report(__LINE__);entry=true;}
   if(a.memory[a.reg.pc]==0x60&&owner<p.functions.size()&&!entry)if(!cut(owner,false))return report(__LINE__);
   for(const auto&m:p.markers)if(a.reg.pc==m.pc[0]){if(b.reg.pc!=m.pc[1])return report(__LINE__);unsigned values[2];for(Machine*c:{&a,&b})values[c->phase]=m.reg==0?c->reg.a:m.reg==1?c->reg.x:m.reg==2?c->reg.y:c->getP()&1;if(values[0]!=values[1])return report(__LINE__);++sourceValues;}
   for(Machine*m:{&a,&b})if(m->reg.pc==p.functions[p.benchmark].pc[m->phase]){benchStart[m->phase]=m->clock;benchReturn[m->phase]=m->stack(m->reg.sp)+1;benchSP[m->phase]=(m->reg.sp+2)&255;}
   bool x=a.step(),y=b.step();bool pending=false;for(const auto&packet:p.packets)if(a.reg.pc==packet.start[0])pending=true;
   if(!x||!y||a.cpu()!=b.cpu()||(a.identity(a.reg.pc)!=b.identity(b.reg.pc)&&!pending)||a.writes!=b.writes||a.reads!=b.reads||a.io!=b.io){std::fprintf(stderr,"post case%llu step%u pc%04x/%04x op%02x/%02x valid%u/%u CPU%u map%u writes%u reads%u io%u\n",(unsigned long long)pairs,count,a.pc,b.pc,a.op,b.op,x,y,a.cpu()==b.cpu(),a.identity(a.reg.pc)==b.identity(b.reg.pc),a.writes==b.writes,a.reads==b.reads,a.io==b.io);return report(__LINE__);}
   for(Machine*m:{&a,&b}){
    for(const auto&e:m->writes)if(e.kind==0&&e.at>=0xc110&&e.at<0xc110+2*p.outputs)(m->phase?writtenB:writtenA)[e.at-0xc110]=true;
    if(benchStart[m->phase]&&m->reg.pc==benchReturn[m->phase]&&m->reg.sp==benchSP[m->phase])benchCycles[m->phase]=m->clock-benchStart[m->phase];
    unsigned pointer=m->word(p.zpSP);if(pointer>=p.base&&pointer<=p.end)(m->phase?softB:softA)=std::max(m->phase?softB:softA,pointer-p.base);
   }
   ++steps;
  }
  if(count>=1000000||a.peak!=b.peak||softA!=softB||!benchCycles[0]||!benchCycles[1])return report(__LINE__);
  if(packetCount!=calls)return report(__LINE__);
  for(const auto&d:p.objects)if(std::memcmp(a.memory+d.at[0],b.memory+d.at[1],d.size))return report(__LINE__);
  for(Machine*m:{&a,&b}){if(m->word(p.zpSP)!=p.base||m->word(p.zpFP)!=p.base||m->memory[p.base-1]!=m->initial[p.base-1]||m->memory[p.end]!=m->initial[p.end])return report(__LINE__);for(unsigned i=0;i<4;++i)if(m->memory[0xc100+i]!=input[i])return report(__LINE__);for(unsigned i=0;i<p.outputs;++i)if(m->word(0xc110+2*i)!=expected[i])return report(__LINE__);if(m->memory[0x3000]!=0x20||m->word(0x3001)!=p.functions[p.main].pc[m->phase]||m->memory[0x3003]!=0x60)return report(__LINE__);}
  for(unsigned i=0;i<2*p.outputs;++i)if(!writtenA[i]||!writtenB[i])return report(__LINE__);
  for(unsigned at=0x100;at<0x200;++at){if(a.memory[at]==b.memory[at])continue;const auto&x=a.last[at-0x100];const auto&y=b.last[at-0x100];if(x.kind!=1||y.kind!=1||x.site!=y.site||x.serial!=y.serial||x.byte!=y.byte||a.memory[at]!=(((x.pc+2)>>(8*x.byte))&255)||b.memory[at]!=(((y.pc+2)>>(8*y.byte))&255)){std::fprintf(stderr,"unattributed hardware byte %04x\n",at);return report(__LINE__);}++hardwareDifferences;}
  for(unsigned at=0;at<65536;++at){if((at>=0x100&&at<0x200)||(at>=a.origin&&at<a.limit)||(at>=b.origin&&at<b.limit)||(at>=0x3000&&at<0x3004))continue;if(a.memory[at]!=b.memory[at]){std::fprintf(stderr,"external RAM %04x\n",at);return report(__LINE__);}}
  uint64_t ca=benchCycles[0],cb=benchCycles[1];oldCycles+=ca;newCycles+=cb;int64_t delta=int64_t(cb)-int64_t(ca);regressions+=delta>0;worst=std::max(worst,delta);peakA=std::max(peakA,a.peak);peakB=std::max(peakB,b.peak);softHighA=std::max(softHighA,softA);softHighB=std::max(softHighB,softB);++pairs;return true;
 };
 std::ifstream cases(argv[4]);std::array<unsigned,4>input;std::array<unsigned,2>expected;unsigned calls,flags,sp;while(cases>>input[0]>>input[1]>>input[2]>>input[3]>>calls>>expected[0]>>expected[1]>>flags>>sp)if(!check(input,calls,expected,flags,sp))return 5;if(!cases.eof()||!pairs)return 4;
 std::printf("{\"status\":\"green\",\"pairs\":%llu,\"matched_instructions\":%llu,\"benchmark_cycles\":[%llu,%llu],\"regressions\":%llu,\"worst_delta\":%lld,\"hardware_peak_including_external_caller\":[%u,%u],\"allocated_stack_high_water\":[%u,%u],\"source_cuts\":[%llu,%llu],\"formal_bytes\":[%llu,%llu],\"source_value_bytes\":%llu,\"source_masks\":[%llu,%llu],\"real_jsrs\":[%llu,%llu],\"validated_return_payload_bytes\":[%llu,%llu],\"actual_word_packet_executions\":%llu,\"changed_raw_hardware_bytes_with_actual_call_provenance\":%llu}\n",(unsigned long long)pairs,(unsigned long long)steps,(unsigned long long)oldCycles,(unsigned long long)newCycles,(unsigned long long)regressions,(long long)worst,peakA,peakB,softHighA,softHighB,(unsigned long long)a.sourceCuts,(unsigned long long)b.sourceCuts,(unsigned long long)a.formalBytes,(unsigned long long)b.formalBytes,(unsigned long long)sourceValues,(unsigned long long)a.seen,(unsigned long long)b.seen,(unsigned long long)a.realCalls,(unsigned long long)b.realCalls,(unsigned long long)a.payloadBytes,(unsigned long long)b.payloadBytes,(unsigned long long)packetsExecuted,(unsigned long long)hardwareDifferences);
}
