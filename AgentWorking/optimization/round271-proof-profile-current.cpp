#include "zeropage_peddle.cpp"
#include <array>
#include <vector>
#include <fstream>
#include <cstdio>
#include <algorithm>
bool report(unsigned line){std::fprintf(stderr,"native failure line%u\n",line);return false;}
struct Ins {unsigned id,pc[2],length,owner;};
struct Fn {unsigned pc[2],result;std::vector<std::array<unsigned,3>>params;};
struct Data {unsigned at[2],size;};
struct Event {unsigned at,value,kind,site,serial;bool operator==(const Event&)const=default;};
struct Producer {unsigned kind=0,site=0,serial=0,pc=0,byte=0;bool operator==(const Producer&)const=default;};
struct Marker{unsigned pc[2],reg;};
struct Inline{unsigned call,oldjoin,newentry,newjoin,slow[2],oldret[2],newret[2];};
struct Plan {Inline in;std::vector<Marker>markers;std::vector<Ins>instructions;std::vector<Fn>functions;std::vector<Data>objects;std::array<unsigned,8>roles;unsigned inlineAt[2],inlineEnd[2];std::array<std::array<int,65536>,2>instruction{},data{};};
class Machine:public ZeroPagePeddleMachine {
public:
 Plan*p=nullptr;unsigned phase=0,origin=0,limit=0,pc=0,op=0,priorSP=0,priorA=0,priorP=0,site=0,serial=0,hw=0,initialSP=0,peak=0,keyIndex=0;bool valid=true,audit=false,oracleActive=false;
 struct HWWrite{unsigned at,value;Producer producer;};std::vector<HWWrite>hwLog;std::array<unsigned char,256>startHardware{};std::array<unsigned char,65536>initial{};std::array<Producer,256>last{};std::vector<unsigned>keys,expectedReads;unsigned readIndex=0;
 std::vector<Event>writes,reads,io;struct Return{unsigned pc,sp,site,serial;};std::vector<Return>returns;
 std::array<unsigned char,9>savedBoard{};std::vector<std::pair<unsigned,unsigned>>visible;unsigned visibleIndex=0,boardAddress=0;
 uint64_t realCalls=0,payloadBytes=0,sourceCuts=0,formalBytes=0,seen=0,boards=0;
 bool load(const char*path){std::ifstream f(path,std::ios::binary);std::vector<unsigned char>b((std::istreambuf_iterator<char>(f)),{});if(b.size()<3)return report(__LINE__);origin=b[0]|unsigned(b[1])<<8;limit=origin+b.size()-2;if(origin!=0x801||limit>=0x3000)return report(__LINE__);for(unsigned i=0;i<65536;++i)initial[i]=(i*29)^(i>>8)^0x73;std::copy(b.begin()+2,b.end(),initial.begin()+origin);initial[0]=0x2f;initial[1]=0x37;return true;}
 unsigned word(unsigned at)const{return memory[at]|unsigned(memory[(at+1)&65535])<<8;}
 unsigned stack(unsigned sp)const{return memory[0x100+((sp+1)&255)]|unsigned(memory[0x100+((sp+2)&255)])<<8;}
 uint64_t cpu()const{return reg.a|(uint64_t(reg.x)<<8)|(uint64_t(reg.y)<<16)|(uint64_t(getP())<<24)|(uint64_t(reg.sp)<<32);}
 unsigned canonical(unsigned at){if(at>=origin&&at<limit){int value=p->data[phase][at];if(value<0){valid=false;return at;}return unsigned(value);}return at;}
 void resetRun(unsigned fn,const std::vector<unsigned>&args,const std::array<unsigned char,9>&board,const std::vector<unsigned>&input,unsigned flags,unsigned sp){
  audit=false;std::memcpy(memory,initial.data(),65536);resetCpu();clock=0;valid=true;oracleActive=false;returns.clear();last.fill({});hwLog.clear();keys=input;keyIndex=0;serial=peak=0;initialSP=sp;pc=op=0;
  for(unsigned i=0;i<9;++i)memory[0x4000+i]=board[i];const auto&f=p->functions[fn];if(!f.pc[phase]||args.size()!=f.params.size()){valid=false;return;}
  for(unsigned i=0;i<args.size();++i){const auto&param=f.params[i];unsigned at=param[phase],width=param[2];if(width==9)for(unsigned j=0;j<9;++j)memory[at+j]=board[j];else for(unsigned j=0;j<width;++j)memory[at+j]=args[i]>>(8*j);}
  // Explicit deterministic GETIN stub, not an instruction or source-boundary
  // substitution. Normal ROM/IRQ behavior is a separate VICE obligation.
  memory[0xffe4]=0xad;memory[0xffe5]=0x30;memory[0xffe6]=0xc1;memory[0xffe7]=0x60;
  memory[0x3000]=0x20;memory[0x3001]=f.pc[phase];memory[0x3002]=f.pc[phase]>>8;memory[0x3003]=0x60;
  memory[0x100+((sp+1)&255)]=0xff;memory[0x100+((sp+2)&255)]=0xcd;
  for(unsigned at=0;at<256;++at)startHardware[at]=memory[0x100+at];
  reg.a=flags^0x56;reg.x=0x9b;reg.y=flags^0xa7;reg.sp=sp;setP(flags);setPc(0x3000);returns.push_back({0xcdff,(sp+2)&255,0,0});
 }
 unsigned identity(unsigned at)const{if(at==0x3000||at==0x3003||at==0xffe4||at==0xffe7||at==0xce00)return 0x70000000+at;int id=p->instruction[phase][at];return id<0?0:1+p->instructions[id].id;}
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
 void beginBoard(){const auto&f=p->functions[p->roles[1]];boardAddress=f.params[0][2]==9?f.params[0][phase]:word(f.params[0][phase]);if(oracleActive||boardAddress<0x200||boardAddress+9>=0x8000){valid=false;return;}unsigned cursor=memory[f.params[1][phase]];for(unsigned j=0;j<9;++j)savedBoard[j]=memory[boardAddress+j];visible.clear();visibleIndex=0;constexpr unsigned offsets[]={214,218,222,374,378,382,534,538,542};for(unsigned cell=0;cell<9;++cell){unsigned value=savedBoard[cell];bool selected=cell==cursor;unsigned color=selected?7:value==1?2:value==2?3:15;for(unsigned pixel=0;pixel<9;++pixel){unsigned offset=offsets[cell]+pixel/3*40+pixel%3;bool filled=value==0?selected:value==1?pixel%2==0:pixel!=4;visible.push_back({0x400+offset,filled?160u:32u});visible.push_back({0xd800+offset,filled?color:15u});}}oracleActive=true;}
 bool step(){
  writes.clear();reads.clear();io.clear();pc=reg.pc;op=memory[pc];site=identity(pc);if(!site)return report(__LINE__);priorSP=reg.sp;priorA=reg.a;priorP=getP();hw=0;prepareReads();
  if(pc==p->functions[p->roles[1]].pc[phase])beginBoard();
  if(op==0x20){unsigned target=word(pc+1);if(!identity(target))return report(__LINE__);returns.push_back({pc+2,priorSP,site,++serial});++realCalls;}
  if(op==0x60&&(returns.empty()||stack(priorSP)!=returns.back().pc))return report(__LINE__);
  if(op==0||op==0x40)return report(__LINE__);unsigned popped=memory[0x100+((priorSP+1)&255)];audit=true;stepInstruction();audit=false;
  if(op==0x20&&(hw!=2||reg.sp!=((priorSP-2)&255)||stack(reg.sp)!=pc+2))return report(__LINE__);
  if(op==0x48&&(hw!=1||reg.sp!=((priorSP-1)&255)))return report(__LINE__);
  if(op==0x68&&(reg.a!=popped||reg.sp!=((priorSP+1)&255)))return report(__LINE__);
  if(op==0x60){auto r=returns.back();if(reg.pc!=r.pc+1||reg.sp!=r.sp)return report(__LINE__);returns.pop_back();if(owner(pc)==p->roles[1]){if(!oracleActive||visibleIndex!=162)return report(__LINE__);for(unsigned j=0;j<9;++j)if(memory[boardAddress+j]!=savedBoard[j])return report(__LINE__);oracleActive=false;++boards;}}
  if(reg.pc!=0xce00)peak=std::max(peak,(initialSP-unsigned(reg.sp))&255);
  return valid&&readIndex==expectedReads.size();
 }
protected:
 peddle::u8 read(peddle::u16 at)override{unsigned value;if(audit&&at==0xc130){if(keyIndex>=keys.size()){valid=false;value=0;}else value=keys[keyIndex++];}else value=ZeroPagePeddleMachine::read(at);
  if(audit){if(at>=0xd000)io.push_back({at,value,0,0,0});if(readIndex<expectedReads.size()&&at==expectedReads[readIndex]){if(at>=0x100&&at<0x200){std::fprintf(stderr,"explicit raw hardware observer with no value mask %04x\n",at);valid=false;}reads.push_back({canonical(at),value,0,0,0});++readIndex;}}
  return value;}
 void write(peddle::u16 at,peddle::u8 value)override{
  if(audit){Event event{at,value,0,0,0};if(at>=0x100&&at<0x200){Producer producer;
    if(op==0x20){unsigned byte=hw==0?1:0;if(hw>=2||at!=0x100+((priorSP-hw)&255)||value!=(((pc+2)>>(8*byte))&255))valid=false;producer={1,site,serial,pc,byte};event={at,byte,1,site,serial};++payloadBytes;}
    else if(op==0x48){if(hw||at!=0x100+priorSP||value!=priorA)valid=false;}
    else if(op==0x08){if(hw||at!=0x100+priorSP||value!=priorP)valid=false;}
    else valid=false;last[at-0x100]=producer;hwLog.push_back({at,value,producer});++hw;
   }else event.at=canonical(at);
   writes.push_back(event);
   if(oracleActive&&((at>=0x400&&at<0x800)||(at>=0xd800&&at<0xdc00))){if(visibleIndex>=visible.size()||visible[visibleIndex]!=std::pair{unsigned(at),unsigned(value)})valid=false;++visibleIndex;}
  }ZeroPagePeddleMachine::write(at,value);
 }
};
std::array<uint64_t,65536>visits{},costs{};
unsigned status(unsigned bits){return 0x20|(bits&15)|((bits&16)<<2)|((bits&32)<<2);}
int main(int argc,char**argv){if(argc!=5)return 2;Plan p;for(auto&v:p.instruction)v.fill(-1);for(auto&v:p.data)v.fill(-1);std::ifstream plan(argv[3]);unsigned n;if(!(plan>>n))return 4;
 for(unsigned i=0;i<n;++i){Ins v;if(!(plan>>v.id>>v.pc[0]>>v.pc[1]>>v.length>>v.owner))return 4;p.instructions.push_back(v);for(unsigned phase=0;phase<2;++phase){if(v.pc[phase]==65536)continue;if(p.instruction[phase][v.pc[phase]]>=0)return 4;p.instruction[phase][v.pc[phase]]=i;}}
 if(!(plan>>n))return 4;for(unsigned i=0;i<n;++i){Data d;if(!(plan>>d.at[0]>>d.at[1]>>d.size))return 4;p.objects.push_back(d);for(unsigned j=0;j<d.size;++j)for(unsigned phase=0;phase<2;++phase){if(p.data[phase][d.at[phase]+j]>=0)return 4;p.data[phase][d.at[phase]+j]=d.at[0]+j;}}
 if(!(plan>>n)||n>=64)return 4;for(unsigned i=0;i<n;++i){Fn f;unsigned count;if(!(plan>>f.pc[0]>>f.pc[1]>>f.result>>count))return 4;for(unsigned j=0;j<count;++j){std::array<unsigned,3>param;if(!(plan>>param[0]>>param[1]>>param[2]))return 4;f.params.push_back(param);}p.functions.push_back(f);}
 for(auto&role:p.roles)if(!(plan>>role)||role>=p.functions.size())return 4;if(!(plan>>p.inlineAt[0]>>p.inlineAt[1]>>p.inlineEnd[0]>>p.inlineEnd[1]))return 4;
 if(!(plan>>n))return 4;for(unsigned i=0;i<n;++i){Marker m;if(!(plan>>m.pc[0]>>m.pc[1]>>m.reg)||m.reg>3)return 4;p.markers.push_back(m);}
 if(!(plan>>p.in.call>>p.in.oldjoin>>p.in.newentry>>p.in.newjoin>>p.in.slow[0]>>p.in.slow[1]>>p.in.oldret[0]>>p.in.oldret[1]>>p.in.newret[0]>>p.in.newret[1]))return 4;
 Machine a,b;a.phase=0;b.phase=1;a.p=b.p=&p;if(!a.load(argv[1])||!b.load(argv[2]))return 3;
 uint64_t pairs=0,steps=0,oldCycles=0,newCycles=0,regressions=0,hardwareDifferences=0,binaryInlines=0,coldInlines=0,removedPayload=0;unsigned peakA=0,peakB=0;int64_t worst=0;std::array<unsigned char,9>board{};std::string mode=argv[4];
 auto cut=[&](unsigned fn){const auto&f=p.functions[fn];++a.sourceCuts;++b.sourceCuts;a.seen|=uint64_t(1)<<fn;b.seen|=uint64_t(1)<<fn;for(const auto&param:f.params)for(unsigned j=0;j<param[2];++j){if(a.memory[param[0]+j]!=b.memory[param[1]+j])return report(__LINE__);++a.formalBytes;++b.formalBytes;}return true;};
 auto check=[&](unsigned role,const std::vector<unsigned>&args,unsigned flags,unsigned sp,bool main,const std::vector<unsigned>&keys,int expected=-1){
  a.resetRun(p.roles[role],args,board,keys,flags,sp);b.resetRun(p.roles[role],args,board,keys,flags,sp);if(!a.valid||!b.valid)return report(__LINE__);unsigned count=0;std::vector<std::pair<unsigned,unsigned>>pairedCalls;
  auto pairedWrites=[&](){if(a.writes.size()!=b.writes.size())return false;for(unsigned i=0;i<a.writes.size();++i){auto x=a.writes[i],y=b.writes[i];if(x.kind==1&&y.kind==1){if(std::find(pairedCalls.begin(),pairedCalls.end(),std::pair{x.serial,y.serial})==pairedCalls.end())return false;x.serial=y.serial=0;}if(x!=y)return false;}return true;};
  auto equal=[&](){return a.cpu()==b.cpu()&&a.identity(a.reg.pc)==b.identity(b.reg.pc);};
  auto registers=[&](){return uint32_t(a.cpu())==uint32_t(b.cpu());};
  auto innerPosition=[&](){if(a.identity(a.reg.pc)==b.identity(b.reg.pc))return true;if(a.reg.pc==p.in.slow[0]&&b.reg.pc==p.in.slow[1])return true;for(unsigned i=0;i<2;++i)if(a.reg.pc==p.in.oldret[i]&&b.reg.pc==p.in.newret[i])return true;return false;};
  while(count++<10000000){
   if(a.reg.pc==p.in.call){
    // Actual source call projection, not an invented after callable entry.
    if(b.reg.pc!=p.in.newentry||a.cpu()!=b.cpu()||a.memory[a.reg.pc]!=0x20||!cut(p.roles[2]))return report(__LINE__);
    unsigned beforeSP=a.reg.sp;uint64_t beforeCPU=a.cpu();unsigned depthA=a.returns.size(),depthB=b.returns.size();bool decimal=a.getP()&8;
    if(!a.step()||a.reg.sp!=((beforeSP-2)&255)||b.reg.sp!=beforeSP||uint32_t(a.cpu())!=uint32_t(beforeCPU)||!a.reads.empty()||!a.io.empty()||a.writes.size()!=2||a.returns.size()!=depthA+1)return report(__LINE__);
    for(const auto&e:a.writes)if(e.kind!=1)return report(__LINE__);
    bool joined=false;
    for(unsigned packetStep=0;packetStep<64;++packetStep){
     if(!registers()||a.reg.sp!=((beforeSP-2)&255)||b.reg.sp!=beforeSP||a.returns.size()!=depthA+1||b.returns.size()!=depthB)return report(__LINE__);
     if(a.reg.pc==p.in.slow[0]){
      if(!decimal||b.reg.pc!=p.in.slow[1]||a.memory[a.reg.pc]!=0x4c||b.memory[b.reg.pc]!=0x20||a.word(a.reg.pc+1)!=p.functions[p.roles[2]].pc[0]||b.word(b.reg.pc+1)!=p.functions[p.roles[2]].pc[1])return report(__LINE__);
      pairedCalls.push_back({a.serial,b.serial+1});
      if(!a.step()||!b.step()||!equal()||!a.writes.empty()||b.writes.size()!=2||!a.reads.empty()||!b.reads.empty()||!a.io.empty()||!b.io.empty())return report(__LINE__);
      for(const auto&e:b.writes)if(e.kind!=1)return report(__LINE__);
      ++coldInlines;joined=true;break;
     }
     int ret=-1;for(unsigned i=0;i<2;++i)if(a.reg.pc==p.in.oldret[i])ret=i;
     if(ret>=0){
      if(decimal||b.reg.pc!=p.in.newret[ret]||a.memory[a.reg.pc]!=0x60||b.memory[b.reg.pc]!=0x4c||b.word(b.reg.pc+1)!=p.in.newjoin)return report(__LINE__);
      if(!a.step()||!b.step()||a.cpu()!=b.cpu()||a.reg.pc!=p.in.oldjoin||b.reg.pc!=p.in.newjoin||a.returns.size()!=depthA||b.returns.size()!=depthB||!a.reads.empty()||!b.reads.empty()||!a.writes.empty()||!b.writes.empty()||!a.io.empty()||!b.io.empty()||!cut(p.roles[2]))return report(__LINE__);
      ++binaryInlines;removedPayload+=2;joined=true;break;
     }
     if(a.identity(a.reg.pc)!=b.identity(b.reg.pc)||a.memory[a.reg.pc]!=b.memory[b.reg.pc])return report(__LINE__);
     if(!a.step()||!b.step()||!registers()||!innerPosition()||a.writes!=b.writes||a.reads!=b.reads||a.io!=b.io)return report(__LINE__);
     for(const auto&e:a.writes)if(e.kind!=0||e.at>=0x100&&e.at<0x200)return report(__LINE__);
     ++steps;
    }
    if(!joined||!equal())return report(__LINE__);
    continue;
   }
   if(!equal()||a.memory[a.reg.pc]!=b.memory[b.reg.pc])return report(__LINE__);
   for(const auto&m:p.markers)if(a.reg.pc==m.pc[0]){uint64_t observed=m.reg==0?255:m.reg==1?uint64_t(255)<<8:m.reg==2?uint64_t(255)<<16:uint64_t(1)<<24;if(b.reg.pc!=m.pc[1]||((a.cpu()^b.cpu())&observed))return report(__LINE__);}
   if(main&&a.reg.pc==0xffe4&&a.keyIndex==a.keys.size()){if(b.reg.pc!=0xffe4||b.keyIndex!=b.keys.size()||a.returns.empty()||b.returns.empty())return report(__LINE__);break;}
   if(a.reg.pc==0xce00){if(main||b.reg.pc!=0xce00||!a.returns.empty()||!b.returns.empty()||a.reg.sp!=((sp+2)&255))return report(__LINE__);break;}
   unsigned own=a.owner(a.reg.pc);bool source=false;for(unsigned fn=0;fn<p.functions.size();++fn)if(a.reg.pc==p.functions[fn].pc[0]){if(!cut(fn))return report(__LINE__);source=true;}
   if(a.memory[a.reg.pc]==0x60&&own<p.functions.size()&&!source)if(!cut(own))return report(__LINE__);
   if(a.reg.pc==p.inlineAt[0]||a.reg.pc==p.inlineEnd[0])if(!cut(p.roles[3]))return report(__LINE__);
   if(a.memory[a.reg.pc]==0x20){if(b.memory[b.reg.pc]!=0x20)return report(__LINE__);pairedCalls.push_back({a.serial+1,b.serial+1});}
   uint64_t clockA=a.clock;bool x=a.step(),y=b.step();if(!x||!y||!(equal()||(a.reg.pc==p.in.call&&b.reg.pc==p.in.newentry&&a.cpu()==b.cpu()))||!pairedWrites()||a.reads!=b.reads||a.io!=b.io){std::fprintf(stderr,"case%llu step%u pc%04x/%04x op%02x/%02x good%u/%u cpu%u pcmap%u writes%u reads%u io%u\n",(unsigned long long)pairs,count,a.pc,b.pc,a.op,b.op,x,y,a.cpu()==b.cpu(),a.identity(a.reg.pc)==b.identity(b.reg.pc),pairedWrites(),a.reads==b.reads,a.io==b.io);return report(__LINE__);}
   ++visits[a.pc];costs[a.pc]+=a.clock-clockA;
   ++steps;
  }
  if(count>=10000000||a.oracleActive||b.oracleActive||b.peak>a.peak)return report(__LINE__);
  for(const auto&d:p.objects)if(std::memcmp(a.memory+d.at[0],b.memory+d.at[1],d.size))return report(__LINE__);
  for(Machine*m:{&a,&b})if(m->memory[0x3000]!=0x20||m->word(0x3001)!=p.functions[p.roles[role]].pc[m->phase]||m->memory[0x3003]!=0x60)return report(__LINE__);
  // Rebuild each last writer from its own actual hardware bus journal. Every
  // actual JSR/RTS already validated its own physical PC+2 payload and SP.
  // Unwritten cells retain the actual own initial bytes; eliminated old-only
  // writes have no invented after producer or normalized payload.
  for(Machine*m:{&a,&b}){
   std::array<Producer,256>derived{};std::array<unsigned char,256>values=m->startHardware;
   for(const auto&e:m->hwLog){derived[e.at-0x100]=e.producer;values[e.at-0x100]=e.value;}
   for(unsigned i=0;i<256;++i)if(m->last[i]!=derived[i]||m->memory[0x100+i]!=values[i])return report(__LINE__);
  }
  for(unsigned at=0x100;at<0x200;++at)hardwareDifferences+=a.memory[at]!=b.memory[at];
  for(auto [lo,hi]:std::array<std::pair<unsigned,unsigned>,4>{{{0,0x100},{0x200,std::min(a.origin,b.origin)},{std::max(a.limit,b.limit),0x3000},{0x3004,65536}}})if(std::memcmp(a.memory+lo,b.memory+lo,hi-lo))return report(__LINE__);
  if(expected>=0&&(a.reg.a|(p.functions[p.roles[role]].result==2?unsigned(a.reg.x)<<8:0))!=unsigned(expected))return report(__LINE__);
  auto ca=a.clock-(main?6:12),cb=b.clock-(main?6:12);oldCycles+=ca;newCycles+=cb;int64_t delta=int64_t(cb)-int64_t(ca);regressions+=delta>0;worst=std::max(worst,delta);peakA=std::max(peakA,a.peak);peakB=std::max(peakB,b.peak);++pairs;return true;
 };
 constexpr unsigned sps[]={16,127,241,249};
 if(mode=="adverse-early"||mode=="adverse-deci"||mode=="adverse-observer"){unsigned index=mode=="adverse-observer"?227:255;if(!check(7,{0x400,0xd800,0,index,index},mode=="adverse-deci"?0x2c:0x24,241,false,{}))return 5;}else if(mode=="cell"){
  constexpr unsigned fsps[]={0,127,249,253};
  for(unsigned cell=0;cell<256;++cell)for(unsigned bits=0;bits<64;++bits)for(unsigned sp:fsps){unsigned index=(cell*17+bits)&255,cursor=(cell+bits*3)&255;if(!check(7,{0x400,0xd800,cell,index,cursor},status(bits),sp,false,{}))return 5;}
  for(unsigned cell:{0u,1u,2u,255u})for(unsigned index=0;index<256;++index)for(unsigned selected=0;selected<2;++selected)for(unsigned d=0;d<2;++d)for(unsigned sp:fsps)if(!check(7,{0x400,0xd800,cell,index,selected?index:((index+1)&255)},status((index&55)|(d?8:0)),sp,false,{}))return 5;
 }else if(mode=="renderer"){constexpr unsigned cursors[]={0,1,2,3,4,5,6,7,8,9,127,255};for(unsigned value=0;value<256;++value)for(unsigned cursor:cursors){board.fill(value);if(!check(1,{0x4000,cursor},status(((value+cursor)&7)|(((value+cursor)&8)<<1)|(((value+cursor)&16)<<1)),sps[(value+cursor)&3],false,{}))return 5;}for(unsigned pattern=0;pattern<6;++pattern)for(unsigned cursor=0;cursor<256;++cursor){for(unsigned i=0;i<9;++i)board[i]=pattern<3?(i+pattern)%3:(i*37+pattern*61)&255;if(!check(1,{0x4000,cursor},status(((pattern+cursor)&7)|(((pattern+cursor)&8)<<1)|(((pattern+cursor)&16)<<1)),sps[(pattern+cursor)&3],false,{}))return 5;}}
 else if(mode=="startup"){for(unsigned bits=0;bits<64;++bits)if(!(bits&8)&&!check(0,{},status(bits),bits&1?127:241,true,{}))return 5;}
 else if(mode=="keys"){
  auto replay=[&](const std::vector<unsigned>&input,unsigned flags){std::vector<unsigned>events;for(unsigned key:input){events.push_back(key);if(key)events.push_back(0);}return check(0,{},flags,241,true,events);};
  for(unsigned key=0;key<256;++key)if(!replay({key},0x20|((key>>5)&7)))return 5;
  const std::vector<std::vector<unsigned>>scenarios={{133,32,29,32,17,32,29,32,17,32,157,32,145,32,13},{134,32,29,32,17,32,157,32,145,32,13,29,32,17,32},{133,32,32,0,29,29,32,17,17,32,157,32,145,32,134,32},{134,32,13,29,32,17,32,157,32,145,32,133,32}};
  for(const auto&keys:scenarios)for(unsigned bits:{0u,7u,48u,55u})if(!replay(keys,status(bits)))return 5;
 }else if(mode=="kernels"){
  constexpr unsigned edges[]={0,1,2,3,7,8,15,16,127,128,255,256,32767,32768,65534,65535};
  auto pixel=[&](unsigned base,unsigned selector,unsigned flags){int expected=-1;if(!(flags&8))expected=(base+(selector>=3?40:0)+(selector>=6?40:0)+(selector==1||selector==4||selector==7?1:selector==2||selector==5||selector==8?2:0))&65535;return check(2,{base,selector},flags,sps[(base+selector)&3],false,{},expected);};
  for(unsigned base=0;base<65536;++base)for(unsigned selector:{0u,3u,6u,8u})if(!pixel(base,selector,0x20|(base&7)))return 5;
  for(unsigned base:edges)for(unsigned selector=0;selector<256;++selector)for(unsigned bits=0;bits<64;++bits)if(!pixel(base,selector,status(bits)))return 5;
  for(unsigned cell=0;cell<256;++cell)for(unsigned selected=0;selected<2;++selected)for(unsigned pixel=0;pixel<256;++pixel){int expected=cell==0?selected:cell==1?(pixel==0||pixel==2||pixel==4||pixel==6||pixel==8):pixel!=4;if(!check(3,{cell,selected,pixel},status((cell+pixel)&63),241,false,{},expected))return 5;}
  for(unsigned cell=0;cell<256;++cell)for(unsigned selected=0;selected<2;++selected)if(!check(4,{cell,selected},0x20|(cell&7),241,false,{},selected?7:cell==1?2:cell==2?3:15))return 5;
  for(unsigned cursor=0;cursor<256;++cursor)for(unsigned key=0;key<256;++key){unsigned expected=key==17?(cursor>=6?cursor-6:cursor+3):key==145?(cursor<3?cursor+6:cursor-3):key==29?(cursor==2||cursor==5||cursor==8?cursor-2:cursor+1):key==157?(cursor==0||cursor==3||cursor==6?cursor+2:cursor-1):cursor;if(!check(5,{cursor,key},0x20|((cursor+key)&7),241,false,{},expected&255))return 5;}
  constexpr unsigned order[]={4,0,2,6,8,1,3,5,7};for(unsigned serial=0;serial<19939;++serial){if(serial<19683){unsigned value=serial;for(auto&c:board){c=value%3;value/=3;}}else board.fill(serial-19683);unsigned expected=255;for(unsigned at:order)if(board[at]==0){expected=at;break;}if(!check(6,{0x4000},0x20|(serial&7),241,false,{},expected))return 5;}
 }
 else return 4;
 for(unsigned pc=0;pc<65536;++pc)if(visits[pc])std::fprintf(stderr,"profile %u %llu %llu\n",pc,(unsigned long long)visits[pc],(unsigned long long)costs[pc]);
 std::printf("{\"status\":\"green\",\"pairs\":%llu,\"matched_instructions\":%llu,\"cycles\":[%llu,%llu],\"regressions\":%llu,\"worst_delta\":%lld,\"hardware_peak\":[%u,%u],\"source_cuts\":[%llu,%llu],\"formal_bytes\":[%llu,%llu],\"source_masks\":[%llu,%llu],\"real_jsrs\":[%llu,%llu],\"validated_return_payload_bytes\":[%llu,%llu],\"changed_raw_hardware_bytes_with_actual_call_provenance\":%llu,\"board_oracles\":[%llu,%llu],\"binary_inlines\":%llu,\"decimal_real_calls\":%llu,\"removed_binary_payload_writes\":%llu}\n",(unsigned long long)pairs,(unsigned long long)steps,(unsigned long long)oldCycles,(unsigned long long)newCycles,(unsigned long long)regressions,(long long)worst,peakA,peakB,(unsigned long long)a.sourceCuts,(unsigned long long)b.sourceCuts,(unsigned long long)a.formalBytes,(unsigned long long)b.formalBytes,(unsigned long long)a.seen,(unsigned long long)b.seen,(unsigned long long)a.realCalls,(unsigned long long)b.realCalls,(unsigned long long)a.payloadBytes,(unsigned long long)b.payloadBytes,(unsigned long long)hardwareDifferences,(unsigned long long)a.boards,(unsigned long long)b.boards,(unsigned long long)binaryInlines,(unsigned long long)coldInlines,(unsigned long long)removedPayload);
}
