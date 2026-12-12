#include "zeropage_peddle.cpp"
#include <array>
#include <vector>
#include <fstream>
#include <cstdio>
#include <algorithm>
bool report(unsigned line){std::fprintf(stderr,"native validation failed line%u\n",line);return false;}
struct Ins {unsigned id,pc[2],length,owner;};
struct Fn {unsigned pc[2],fp,sp;std::vector<std::array<unsigned,3>>params;};
struct Data {unsigned at[2],size;};
struct Event {unsigned at,value,kind,site,serial;bool operator==(const Event&)const=default;};
struct Producer {unsigned kind=0,site=0,serial=0,pc=0,byte=0;bool operator==(const Producer&)const=default;};
struct Marker {unsigned pc[2],id,byte,reg;};
struct Removed {unsigned pc,next,mask,callee;};
struct Plan {unsigned base,end,zpSP,zpFP,main,benchmark,outputs;std::vector<Ins>instructions;std::vector<Fn>functions;std::vector<Data>objects;std::vector<Marker>markers;std::vector<Removed>removed;std::array<std::array<int,65536>,2>instruction{},data{};};
class Machine:public ZeroPagePeddleMachine {
public:
 Plan*p=nullptr;unsigned phase=0,origin=0,limit=0,pc=0,op=0,priorSP=0,priorA=0,priorP=0,site=0,serial=0,hw=0,initialSP=0,peak=0;bool valid=true,audit=false;
 struct HWWrite{unsigned at,value;Producer producer;};std::vector<HWWrite>hwLog;std::array<unsigned char,256>startHardware{};std::array<unsigned char,65536>initial{};std::array<Producer,256>last{};std::vector<unsigned>expectedReads;unsigned readIndex=0;
 std::vector<Event>writes,reads,io;struct Return{unsigned pc,sp,site,serial;};std::vector<Return>returns;
 uint64_t realCalls=0,payloadBytes=0,sourceCuts=0,formalBytes=0,seen=0;
 bool load(const char*path){std::ifstream f(path,std::ios::binary);std::vector<unsigned char>b((std::istreambuf_iterator<char>(f)),{});if(b.size()<3)return report(__LINE__);origin=b[0]|unsigned(b[1])<<8;limit=origin+b.size()-2;if(origin!=0x801||limit>=0x3000)return report(__LINE__);for(unsigned i=0;i<65536;++i)initial[i]=(i*29)^(i>>8)^0x73;std::copy(b.begin()+2,b.end(),initial.begin()+origin);initial[0]=0x2f;initial[1]=0x37;return true;}
 unsigned word(unsigned at)const{return memory[at]|unsigned(memory[(at+1)&65535])<<8;}
 unsigned stack(unsigned sp)const{return memory[0x100+((sp+1)&255)]|unsigned(memory[0x100+((sp+2)&255)])<<8;}
 uint64_t cpu()const{return reg.a|(uint64_t(reg.x)<<8)|(uint64_t(reg.y)<<16)|(uint64_t(getP())<<24)|(uint64_t(reg.sp)<<32);}
 unsigned canonical(unsigned at){if(at>=origin&&at<limit){int value=p->data[phase][at];if(value<0){valid=false;return at;}return unsigned(value);}return at;}
 void resetRun(const std::array<unsigned,4>&inputs,unsigned flags,unsigned sp){
  audit=false;std::memcpy(memory,initial.data(),65536);resetCpu();clock=0;valid=true;returns.clear();last.fill({});hwLog.clear();serial=peak=0;initialSP=sp;pc=op=0;
  for(unsigned i=0;i<4;++i)memory[0xc100+i]=inputs[i];
  const auto&f=p->functions[p->main];memory[0x3000]=0x20;memory[0x3001]=f.pc[phase];memory[0x3002]=f.pc[phase]>>8;memory[0x3003]=0x60;
  memory[0x100+((sp+1)&255)]=0xff;memory[0x100+((sp+2)&255)]=0xcd;
  for(unsigned i=0;i<256;++i)startHardware[i]=memory[0x100+i];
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
  if(op==0x20){unsigned target=word(pc+1);if(!identity(target))return report(__LINE__);returns.push_back({pc+2,priorSP,site,++serial});++realCalls;}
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
  if(audit){if(at>=0xd000)io.push_back({at,value,0,0,0});if(readIndex<expectedReads.size()&&at==expectedReads[readIndex]){if(at>=0x100&&at<0x200)valid=false;reads.push_back({canonical(at),value,0,0,0});++readIndex;}}
  return value;}
 void write(peddle::u16 at,peddle::u8 value)override{
  if(audit){Event event{at,value,0,0,0};if(at>=0x100&&at<0x200){Producer producer;
    if(op==0x20){unsigned byte=hw==0?1:0;if(hw>=2||at!=0x100+((priorSP-hw)&255)||value!=(((pc+2)>>(8*byte))&255))valid=false;producer={1,site,serial,pc,byte};event={at,byte,1,site,serial};++payloadBytes;}
    else if(op==0x48){if(hw||at!=0x100+priorSP||value!=priorA)valid=false;}
    else if(op==0x08){if(hw||at!=0x100+priorSP||value!=priorP)valid=false;}
    else valid=false;last[at-0x100]=producer;hwLog.push_back({at,value,producer});++hw;
   }else event.at=canonical(at);
   writes.push_back(event);

  }ZeroPagePeddleMachine::write(at,value);
 }
};

constexpr uint64_t A=255,X=uint64_t(255)<<8,Y=uint64_t(255)<<16,C=uint64_t(1)<<24,Z=uint64_t(2)<<24,N=uint64_t(128)<<24,V=uint64_t(64)<<24,D=uint64_t(8)<<24,I=uint64_t(4)<<24,SP=uint64_t(255)<<32,NZ=N|Z,FLAGS=uint64_t(255)<<24,ALL=A|X|Y|FLAGS|SP;
uint64_t unpack(unsigned m){uint64_t out=0;for(auto [k,v]:std::array<std::pair<unsigned,uint64_t>,10>{{{1,A},{2,X},{4,Y},{8,SP},{16,C},{32,N},{64,Z},{128,V},{256,D},{512,I}}})if(m&k)out|=v;return out;}
struct Effect{uint64_t read,write;bool known;};
Effect effect(unsigned op){
 auto e=[](uint64_t r,uint64_t w){return Effect{r,w,true};};
 switch(op){
 case 0xa9:case 0xa5:case 0xad:return e(0,A|NZ);
 case 0xb5:case 0xbd:case 0xa1:return e(X,A|NZ);case 0xb9:case 0xb1:return e(Y,A|NZ);
 case 0xa2:case 0xa6:case 0xae:return e(0,X|NZ);case 0xb6:case 0xbe:return e(Y,X|NZ);
 case 0xa0:case 0xa4:case 0xac:return e(0,Y|NZ);case 0xb4:case 0xbc:return e(X,Y|NZ);
 case 0x85:case 0x8d:return e(A,0);case 0x95:case 0x9d:case 0x81:return e(A|X,0);case 0x99:case 0x91:return e(A|Y,0);
 case 0x86:case 0x8e:return e(X,0);case 0x96:return e(X|Y,0);case 0x84:case 0x8c:return e(Y,0);case 0x94:return e(Y|X,0);
 case 0x69:case 0x65:case 0x6d:case 0xe9:case 0xe5:case 0xed:return e(A|C|D,A|NZ|C|V);
 case 0x75:case 0x7d:case 0x61:case 0xf5:case 0xfd:case 0xe1:return e(A|C|D|X,A|NZ|C|V);
 case 0x79:case 0x71:case 0xf9:case 0xf1:return e(A|C|D|Y,A|NZ|C|V);
 case 0xc9:case 0xc5:case 0xcd:return e(A,NZ|C);case 0xd5:case 0xdd:case 0xc1:return e(A|X,NZ|C);case 0xd9:case 0xd1:return e(A|Y,NZ|C);
 case 0xe0:case 0xe4:case 0xec:return e(X,NZ|C);case 0xc0:case 0xc4:case 0xcc:return e(Y,NZ|C);
 case 0x29:case 0x25:case 0x2d:case 0x09:case 0x05:case 0x0d:case 0x49:case 0x45:case 0x4d:return e(A,A|NZ);
 case 0x35:case 0x3d:case 0x21:case 0x15:case 0x1d:case 0x01:case 0x55:case 0x5d:case 0x41:return e(A|X,A|NZ);
 case 0x39:case 0x31:case 0x19:case 0x11:case 0x59:case 0x51:return e(A|Y,A|NZ);
 case 0x24:case 0x2c:return e(A,NZ|V);
 case 0x0a:case 0x4a:return e(A,A|NZ|C);case 0x2a:case 0x6a:return e(A|C,A|NZ|C);
 case 0x06:case 0x0e:case 0x46:case 0x4e:return e(0,NZ|C);case 0x16:case 0x1e:case 0x56:case 0x5e:return e(X,NZ|C);
 case 0x26:case 0x2e:case 0x66:case 0x6e:return e(C,NZ|C);case 0x36:case 0x3e:case 0x76:case 0x7e:return e(X|C,NZ|C);
 case 0xe6:case 0xee:case 0xc6:case 0xce:return e(0,NZ);case 0xf6:case 0xfe:case 0xd6:case 0xde:return e(X,NZ);
 case 0xaa:return e(A,X|NZ);case 0xa8:return e(A,Y|NZ);case 0x8a:return e(X,A|NZ);case 0x98:return e(Y,A|NZ);
 case 0xe8:case 0xca:return e(X,X|NZ);case 0xc8:case 0x88:return e(Y,Y|NZ);
 case 0x18:case 0x38:return e(0,C);case 0xb8:return e(0,V);
 case 0x90:case 0xb0:return e(C,0);case 0xf0:case 0xd0:return e(Z,0);case 0x10:case 0x30:return e(N,0);case 0x50:case 0x70:return e(V,0);
 case 0x48:return e(A,0);case 0x68:return e(0,A|NZ);case 0x08:return e(FLAGS,0);case 0x28:return e(0,FLAGS);
 case 0xba:return e(SP,X|NZ);case 0x9a:return e(X,SP);case 0x4c:case 0xea:return e(0,0);case 0x20:return e(SP,0);case 0x60:return e(ALL,0);
 default:return{ALL,ALL,false};
 }}
int main(int argc,char**argv){
 if(argc!=5)return 2;Plan p;for(auto&v:p.instruction)v.fill(-1);for(auto&v:p.data)v.fill(-1);std::ifstream plan(argv[3]);
 if(!(plan>>p.base>>p.end>>p.zpSP>>p.zpFP>>p.main>>p.benchmark>>p.outputs))return 4;unsigned n;
 if(!(plan>>n))return 4;for(unsigned i=0;i<n;++i){Ins v;if(!(plan>>v.id>>v.pc[0]>>v.pc[1]>>v.length>>v.owner))return 4;p.instructions.push_back(v);for(unsigned phase=0;phase<2;++phase)if(v.pc[phase]){if(p.instruction[phase][v.pc[phase]]>=0)return 4;p.instruction[phase][v.pc[phase]]=i;}}
 if(!(plan>>n))return 4;for(unsigned i=0;i<n;++i){Data d;if(!(plan>>d.at[0]>>d.at[1]>>d.size))return 4;p.objects.push_back(d);for(unsigned j=0;j<d.size;++j)for(unsigned phase=0;phase<2;++phase){if(p.data[phase][d.at[phase]+j]>=0)return 4;p.data[phase][d.at[phase]+j]=d.at[0]+j;}}
 if(!(plan>>n)||n>=64)return 4;for(unsigned i=0;i<n;++i){Fn f;unsigned count;if(!(plan>>f.pc[0]>>f.pc[1]>>f.fp>>f.sp>>count))return 4;for(unsigned j=0;j<count;++j){std::array<unsigned,3>param;if(!(plan>>param[0]>>param[1]>>param[2]))return 4;f.params.push_back(param);}p.functions.push_back(f);}
 if(!(plan>>n))return 4;for(unsigned i=0;i<n;++i){Marker v;if(!(plan>>v.pc[0]>>v.pc[1]>>v.id>>v.byte>>v.reg)||v.reg>3)return 4;p.markers.push_back(v);}
 if(!(plan>>n))return 4;for(unsigned i=0;i<n;++i){Removed r;if(!(plan>>r.pc>>r.next>>r.mask>>r.callee))return 4;p.removed.push_back(r);}
 Machine a,b;a.phase=0;b.phase=1;a.p=b.p=&p;if(!a.load(argv[1])||!b.load(argv[2]))return 3;
 uint64_t pairs=0,steps=0,oldCycles=0,newCycles=0,regressions=0,hardwareDifferences=0,removedExecutions=0,sourceValues=0,pendingCallEntries=0;int64_t worst=0;unsigned peakA=0,peakB=0,softHighA=0,softHighB=0;
 auto cut=[&](unsigned fn,bool entry){const auto&f=p.functions[fn];++a.sourceCuts;++b.sourceCuts;a.seen|=uint64_t(1)<<fn;b.seen|=uint64_t(1)<<fn;
  if(p.base&&!(entry&&fn==p.main))for(Machine*m:{&a,&b})if(m->word(p.zpFP)!=f.fp||m->word(p.zpSP)!=f.sp)return report(__LINE__);
  for(const auto&param:f.params)for(unsigned j=0;j<param[2];++j){if(a.memory[param[0]+j]!=b.memory[param[1]+j])return report(__LINE__);++a.formalBytes;++b.formalBytes;}return true;};
 auto check=[&](const std::array<unsigned,4>&input,unsigned calls,const std::array<unsigned,2>&expected,unsigned flags,unsigned sp){
  a.resetRun(input,flags,sp);b.resetRun(input,flags,sp);unsigned count=0;uint64_t pending=0;std::array<unsigned,40>permission{};std::array<bool,4>writtenA{},writtenB{};std::array<uint64_t,2>benchStart{},benchCycles{};std::array<unsigned,2>benchReturn{},benchSP{};unsigned softA=0,softB=0;
  while(count++<1000000){
   bool moved;do{moved=false;for(const auto&r:p.removed)if(a.reg.pc==r.pc){
    if(b.reg.pc!=r.next)return report(__LINE__);unsigned op=a.memory[a.reg.pc],length=1,aa=a.reg.a,xx=a.reg.x,yy=a.reg.y,pp=a.getP();auto nz=[&](unsigned value){pp=(pp&0x7d)|(value?0:2)|(value&0x80);};
    switch(op){case 0xa9:aa=a.memory[a.reg.pc+1];nz(aa);length=2;break;case 0xa2:xx=a.memory[a.reg.pc+1];nz(xx);length=2;break;case 0xa0:yy=a.memory[a.reg.pc+1];nz(yy);length=2;break;
     case 0xaa:xx=aa;nz(xx);break;case 0xa8:yy=aa;nz(yy);break;case 0x8a:aa=xx;nz(aa);break;case 0x98:aa=yy;nz(aa);break;
     case 0xe8:xx=(xx+1)&255;nz(xx);break;case 0xca:xx=(xx-1)&255;nz(xx);break;case 0xc8:yy=(yy+1)&255;nz(yy);break;case 0x88:yy=(yy-1)&255;nz(yy);break;
     case 0x18:pp&=~1;break;case 0x38:pp|=1;break;case 0xb8:pp&=~64;break;default:return report(__LINE__);}
    uint64_t writes=unpack(r.mask);auto e=effect(op);if(!e.known||e.write!=writes)return report(__LINE__);uint64_t expectedCPU=aa|(uint64_t(xx)<<8)|(uint64_t(yy)<<16)|(uint64_t(pp)<<24)|(uint64_t(a.reg.sp)<<32);unsigned pc=a.reg.pc;
    if(!a.step()||a.reg.pc!=pc+length||a.cpu()!=expectedCPU||!a.reads.empty()||!a.writes.empty()||!a.io.empty())return report(__LINE__);
    pending|=writes;for(unsigned bit=0;bit<40;++bit)if((writes>>bit)&1)permission[bit]=r.callee;moved=true;++removedExecutions;
   }}while(moved);
   if(a.identity(a.reg.pc)!=b.identity(b.reg.pc)||((a.cpu()^b.cpu())&~pending)||a.memory[a.reg.pc]!=b.memory[b.reg.pc])return report(__LINE__);
   if(a.reg.pc==0xce00){if(pending||!a.returns.empty()||!b.returns.empty()||a.reg.sp!=((sp+2)&255))return report(__LINE__);break;}
   unsigned owner=a.owner(a.reg.pc);bool entry=false;for(unsigned fn=0;fn<p.functions.size();++fn)if(a.reg.pc==p.functions[fn].pc[0]){if(!cut(fn,true))return report(__LINE__);entry=true;}
   if(a.memory[a.reg.pc]==0x60&&owner<p.functions.size()&&!entry)if(!cut(owner,false))return report(__LINE__);
   for(const auto&m:p.markers)if(a.reg.pc==m.pc[0]){uint64_t mask=m.reg==0?A:m.reg==1?X:m.reg==2?Y:C;if(b.reg.pc!=m.pc[1]||(pending&mask)||((a.cpu()^b.cpu())&mask))return report(__LINE__);++sourceValues;}
   unsigned op=a.memory[a.reg.pc];auto e=effect(op);if(pending&&(!e.known||(pending&e.read))){std::fprintf(stderr,"pending value read opcode%02x pending%llx raw CPU equality %u\n",op,(unsigned long long)pending,a.cpu()==b.cpu());return report(__LINE__);}
   if(pending&&op==0x20){unsigned target=a.word(a.reg.pc+1),fn=p.functions.size();for(unsigned i=0;i<p.functions.size();++i)if(target==p.functions[i].pc[0]&&b.word(b.reg.pc+1)==p.functions[i].pc[1])fn=i;for(unsigned bit=0;bit<40;++bit)if((pending>>bit)&1)if(permission[bit]!=fn+1)return report(__LINE__);++pendingCallEntries;}
   for(Machine*m:{&a,&b})if(m->reg.pc==p.functions[p.benchmark].pc[m->phase]){benchStart[m->phase]=m->clock;benchReturn[m->phase]=m->stack(m->reg.sp)+1;benchSP[m->phase]=(m->reg.sp+2)&255;}
   uint64_t next=pending&~e.write;bool x=a.step(),y=b.step();bool deferred=false;for(const auto&r:p.removed)if(a.reg.pc==r.pc)deferred=true;
   if(!x||!y||((a.cpu()^b.cpu())&~next)||(a.identity(a.reg.pc)!=b.identity(b.reg.pc)&&!deferred)||a.writes!=b.writes||a.reads!=b.reads||a.io!=b.io){std::fprintf(stderr,"case%llu step%u pc%04x/%04x op%02x/%02x good%u/%u CPU%u map%u writes%u reads%u io%u\n",(unsigned long long)pairs,count,a.pc,b.pc,a.op,b.op,x,y,a.cpu()==b.cpu(),a.identity(a.reg.pc)==b.identity(b.reg.pc),a.writes==b.writes,a.reads==b.reads,a.io==b.io);return report(__LINE__);}pending=next;
   for(Machine*m:{&a,&b}){for(const auto&e:m->writes)if(e.kind==0&&e.at>=0xc110&&e.at<0xc110+2*p.outputs)(m->phase?writtenB:writtenA)[e.at-0xc110]=true;if(benchStart[m->phase]&&m->reg.pc==benchReturn[m->phase]&&m->reg.sp==benchSP[m->phase])benchCycles[m->phase]=m->clock-benchStart[m->phase];if(p.base){unsigned pointer=m->word(p.zpSP);if(pointer>=p.base&&pointer<=p.end)(m->phase?softB:softA)=std::max(m->phase?softB:softA,pointer-p.base);}}
   ++steps;
  }
  if(pending||count>=1000000||a.peak!=b.peak||softA!=softB||!benchCycles[0]||!benchCycles[1])return report(__LINE__);
  for(const auto&d:p.objects)if(std::memcmp(a.memory+d.at[0],b.memory+d.at[1],d.size))return report(__LINE__);
  for(Machine*m:{&a,&b}){if(p.base&&(m->word(p.zpSP)!=p.base||m->word(p.zpFP)!=p.base||m->memory[p.base-1]!=m->initial[p.base-1]||m->memory[p.end]!=m->initial[p.end]))return report(__LINE__);for(unsigned i=0;i<4;++i)if(m->memory[0xc100+i]!=input[i])return report(__LINE__);for(unsigned i=0;i<p.outputs;++i)if(m->word(0xc110+2*i)!=expected[i])return report(__LINE__);if(m->memory[0x3000]!=0x20||m->word(0x3001)!=p.functions[p.main].pc[m->phase]||m->memory[0x3003]!=0x60)return report(__LINE__);}
  for(unsigned i=0;i<2*p.outputs;++i)if(!writtenA[i]||!writtenB[i])return report(__LINE__);
  for(Machine*m:{&a,&b}){std::array<Producer,256>derived{};std::array<unsigned char,256>values=m->startHardware;for(const auto&e:m->hwLog){derived[e.at-0x100]=e.producer;values[e.at-0x100]=e.value;}for(unsigned i=0;i<256;++i)if(m->last[i]!=derived[i]||m->memory[0x100+i]!=values[i])return report(__LINE__);}
  for(unsigned at=0x100;at<0x200;++at)hardwareDifferences+=a.memory[at]!=b.memory[at];
  for(unsigned at=0;at<65536;++at){if((at>=0x100&&at<0x200)||(at>=a.origin&&at<a.limit)||(at>=b.origin&&at<b.limit)||(at>=0x3000&&at<0x3004))continue;if(a.memory[at]!=b.memory[at])return report(__LINE__);}
  uint64_t ca=benchCycles[0],cb=benchCycles[1];oldCycles+=ca;newCycles+=cb;int64_t delta=int64_t(cb)-int64_t(ca);regressions+=delta>0;worst=std::max(worst,delta);peakA=std::max(peakA,a.peak);peakB=std::max(peakB,b.peak);softHighA=std::max(softHighA,softA);softHighB=std::max(softHighB,softB);++pairs;return true;
 };
 std::ifstream cases(argv[4]);std::array<unsigned,4>input;std::array<unsigned,2>expected;unsigned calls,flags,sp;while(cases>>input[0]>>input[1]>>input[2]>>input[3]>>calls>>expected[0]>>expected[1]>>flags>>sp)if(!check(input,calls,expected,flags,sp))return 5;if(!cases.eof()||!pairs)return 4;
 std::printf("{\"status\":\"green\",\"pairs\":%llu,\"matched_instructions\":%llu,\"benchmark_cycles\":[%llu,%llu],\"regressions\":%llu,\"worst_delta\":%lld,\"hardware_peak_including_external_caller\":[%u,%u],\"allocated_stack_high_water\":[%u,%u],\"source_cuts\":[%llu,%llu],\"formal_bytes\":[%llu,%llu],\"source_value_bytes\":%llu,\"source_masks\":[%llu,%llu],\"real_jsrs\":[%llu,%llu],\"validated_return_payload_bytes\":[%llu,%llu],\"actual_removed_pure_instructions\":%llu,\"actual_pending_private_call_entries\":%llu,\"changed_raw_hardware_bytes_with_actual_call_provenance\":%llu}\n",(unsigned long long)pairs,(unsigned long long)steps,(unsigned long long)oldCycles,(unsigned long long)newCycles,(unsigned long long)regressions,(long long)worst,peakA,peakB,softHighA,softHighB,(unsigned long long)a.sourceCuts,(unsigned long long)b.sourceCuts,(unsigned long long)a.formalBytes,(unsigned long long)b.formalBytes,(unsigned long long)sourceValues,(unsigned long long)a.seen,(unsigned long long)b.seen,(unsigned long long)a.realCalls,(unsigned long long)b.realCalls,(unsigned long long)a.payloadBytes,(unsigned long long)b.payloadBytes,(unsigned long long)removedExecutions,(unsigned long long)pendingCallEntries,(unsigned long long)hardwareDifferences);
}
