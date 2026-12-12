#include "zeropage_peddle.cpp"
#include <array>
#include <cstdio>
#include <fstream>
#include <iterator>
#include <algorithm>
#include <vector>
struct Span{unsigned oldAddress,newAddress,size,poison;};
struct Pair{unsigned oldPc,newPc,op,width,line;int targetLine;};
struct Erase{unsigned call,entry,ret,after,begin,end,entryLine;};
struct Source{unsigned oldPc,newPc,oldReg,newReg,line,kind,id,cell,byte;};
struct Cell{unsigned oldAddress,newAddress,width,virt;};
struct Event{unsigned address,value;bool write;bool operator==(const Event&)const=default;};
struct Tag{unsigned identity=0,value=0;};
struct Shared{std::array<bool,256>permission{},pairPermission{};bool active=false;unsigned activeId=0,callerSp=0;};
class Machine:public ZeroPagePeddleMachine{public:
 Shared*shared=nullptr;bool now=false,valid=true,capture=false,erasedStep=false;unsigned origin=0,end=0,pc=0,sp=0,op=0,serial=0,pushes=0,peak=0;
 std::vector<uint8_t>image;std::array<int,65536>mapped;std::array<bool,65536>code{};std::array<Tag,256>tags{};std::vector<Event>events;
 bool load(const char*path){std::ifstream f(path,std::ios::binary);std::vector<uint8_t>p{std::istreambuf_iterator<char>(f),{}};if(p.size()<3)return false;origin=p[0]|unsigned(p[1])<<8;end=origin+p.size()-2;if(origin<0x200||end>=0xc000)return false;image.assign(p.begin()+2,p.end());mapped.fill(-1);for(unsigned i=origin;i<end;++i)code[i]=true;return true;}
 unsigned regValue(unsigned r)const{return r==0?reg.a:r==1?reg.x:reg.y;}
 unsigned canonical(unsigned a)const{return mapped[a]>=0?unsigned(mapped[a]):a;}
 int dataRead()const{
  unsigned z=memory[(reg.pc+1)&65535],a=z|(unsigned(memory[(reg.pc+2)&65535])<<8),o=memory[reg.pc];
  if((o&3)==1&&(o&0xe0)!=0x80){switch((o>>2)&7){case 0:{unsigned p=(z+reg.x)&255;return memory[p]|unsigned(memory[(p+1)&255])<<8;}case 1:return z;case 2:return -1;case 3:return a;case 4:return ((memory[z]|unsigned(memory[(z+1)&255])<<8)+reg.y)&65535;case 5:return(z+reg.x)&255;case 6:return(a+reg.y)&65535;case 7:return(a+reg.x)&65535;}}
  switch(o){case 0xa6:case 0xa4:case 0x24:case 0xc4:case 0xe4:case 0x06:case 0x26:case 0x46:case 0x66:case 0xc6:case 0xe6:return z;case 0xae:case 0xac:case 0x2c:case 0xcc:case 0xec:case 0x0e:case 0x2e:case 0x4e:case 0x6e:case 0xce:case 0xee:return a;case 0xb6:return(z+reg.y)&255;case 0xb4:case 0x16:case 0x36:case 0x56:case 0x76:case 0xd6:case 0xf6:return(z+reg.x)&255;case 0xbe:return(a+reg.y)&65535;case 0xbc:case 0x1e:case 0x3e:case 0x5e:case 0x7e:case 0xde:case 0xfe:return(a+reg.x)&65535;default:return -1;}
 }
 void begin(bool erased,unsigned callSerial){pc=reg.pc;sp=reg.sp;op=memory[pc];pushes=0;serial=callSerial;erasedStep=erased;events.clear();capture=true;int address=dataRead();if(!erased&&address>=0&&code[address])valid=false;}
 void step(){stepInstruction();capture=false;}
 uint8_t read(peddle::u16 address)override{
  auto value=ZeroPagePeddleMachine::read(address);if(!capture)return value;
  if(address>=0x100&&address<0x200){unsigned i=address-0x100;auto tag=tags[i];if(tag.identity&&value!=tag.value)valid=false;
   if(erasedStep){return value;}
   if(shared->active){valid=false;return value;}
   bool unused=(op==0x20||op==0x60||op==0x28)&&i==sp;
   if(shared->pairPermission[i]){if(!unused)valid=false;events.push_back({address,0x7fffffff,false});}
   else events.push_back({address,tag.identity?0x10000+tag.identity:unsigned(value),false});
  }else if(!code[address]){
   if(erasedStep){if(mapped[address]<0)valid=false;}
   else events.push_back({canonical(address),value,false});
  }
  return value;
 }
 void write(peddle::u16 address,peddle::u8 value)override{
  if(capture){if(code[address])valid=false;
   if(address>=0x100&&address<0x200){unsigned i=address-0x100;Tag tag{};
    if(op==0x20){unsigned expectedAddress=0x100+((sp-pushes)&255),ret=(pc+2)&65535;unsigned expected=pushes==0?ret>>8:ret&255;if(pushes>=2||address!=expectedAddress||value!=expected)valid=false;tag={erasedStep?0x80000000u+pushes:serial*2+pushes+1,value};++pushes;}
    tags[i]=tag;if(!erasedStep){if(shared->active)valid=false;events.push_back({address,tag.identity?0x10000+tag.identity:unsigned(value),true});}
   }else{if(erasedStep)valid=false;events.push_back({canonical(address),value,true});}
  }
  ZeroPagePeddleMachine::write(address,value);
 }
};
struct Hook{unsigned oldTarget,newTarget,kind,value,address,id;};
struct Proof{
 Machine old,now;Shared shared;std::vector<Span>spans;std::vector<Pair>pairs;std::vector<Erase>erases;std::vector<Source>sources;std::vector<Cell>cells;std::vector<std::array<unsigned,2>>oldSource,newSource;std::array<int,65536>pairAt{},callAt{},retAt{},sourceAt{};std::vector<int>sourceNext;
 std::vector<Hook>hooks;std::array<unsigned,256>hits{};bool noLifetime=false,injectStack=false,injected=false;unsigned entries[2]{},mode=0,initialSp=0,incoming=0,serial=0;uint64_t wordChecks=0,sourceChecks=0,pairedInstructions=0,erasedCalls=0,boundaries=0,cases=0,oldCycles=0,newCycles=0;unsigned peakOld=0,peakNew=0;
 bool initialize(const char*plan){std::ifstream in(plan);unsigned ns,np,ne,nv,nc,nh;if(!(in>>entries[0]>>entries[1]>>mode>>ns>>np>>ne>>nv>>nc>>nh))return false;hooks.resize(nh);for(auto&h:hooks)if(!(in>>h.oldTarget>>h.newTarget>>h.kind>>h.value>>h.address>>h.id)||h.kind>6||h.id>=256)return false;spans.resize(ns);pairs.resize(np);erases.resize(ne);sources.resize(nv);cells.resize(nc);oldSource.resize(nc);newSource.resize(nc);
  for(auto&s:spans)if(!(in>>s.oldAddress>>s.newAddress>>s.size>>s.poison))return false;
  for(auto&p:pairs)if(!(in>>p.oldPc>>p.newPc>>p.op>>p.width>>p.line>>p.targetLine))return false;
  for(auto&e:erases)if(!(in>>e.call>>e.entry>>e.ret>>e.after>>e.begin>>e.end>>e.entryLine))return false;
  for(auto&s:sources)if(!(in>>s.oldPc>>s.newPc>>s.oldReg>>s.newReg>>s.line>>s.kind>>s.id>>s.cell>>s.byte)||s.oldReg>2||s.newReg>2||s.kind>2||s.cell>=nc||s.byte>1)return false;
  for(auto&c:cells)if(!(in>>c.oldAddress>>c.newAddress>>c.width>>c.virt)||c.width<1||c.width>2||c.virt>1||bool(c.oldAddress)!=bool(c.newAddress)||(!c.virt&&!c.oldAddress))return false;
  pairAt.fill(-1);callAt.fill(-1);retAt.fill(-1);sourceAt.fill(-1);old.shared=now.shared=&shared;now.now=true;
  for(unsigned i=0;i<pairs.size();++i){auto p=pairs[i];if(pairAt[p.oldPc]>=0||p.oldPc<old.origin||p.oldPc>=old.end||p.newPc<now.origin||p.newPc>=now.end||old.image[p.oldPc-old.origin]!=p.op||now.image[p.newPc-now.origin]!=p.op)return false;pairAt[p.oldPc]=i;}
  for(unsigned i=0;i<erases.size();++i){auto e=erases[i];if(e.call<old.origin||e.call+2>=old.end||e.ret<old.origin||e.ret>=old.end||e.begin<now.origin||e.end>=now.end||callAt[e.call]>=0||retAt[e.ret]>=0)return false;if(old.image[e.call-old.origin]!=0x20||old.image[e.ret-old.origin]!=0x60||e.after!=e.call+3)return false;unsigned target=old.image[e.call-old.origin+1]|unsigned(old.image[e.call-old.origin+2])<<8;if(target!=e.entry)return false;callAt[e.call]=i;retAt[e.ret]=i;}
  for(unsigned i=0;i<sources.size();++i){auto s=sources[i];sourceNext.push_back(sourceAt[s.oldPc]);sourceAt[s.oldPc]=i;}
  unsigned id=0;for(auto s:spans){if(!s.size||s.oldAddress<old.origin||s.oldAddress+s.size>old.end||s.newAddress<now.origin||s.newAddress+s.size>now.end)return false;for(unsigned i=0;i<s.size;++i){unsigned a=s.oldAddress+i,b=s.newAddress+i;if(old.mapped[a]>=0||now.mapped[b]>=0)return false;old.mapped[a]=now.mapped[b]=0x10000+id++;old.code[a]=now.code[b]=false;if(old.image[a-old.origin]!=now.image[b-now.origin])return false;}}
  return true;
 }
 bool cpu(bool active){if(old.reg.a!=now.reg.a||old.reg.x!=now.reg.x||old.reg.y!=now.reg.y||old.getP()!=now.getP())return false;if(active)return old.reg.sp==uint8_t(shared.callerSp-2)&&now.reg.sp==shared.callerSp;return old.reg.sp==now.reg.sp;}
 bool source(unsigned kind,unsigned id){for(int i=sourceAt[old.reg.pc];i!=-1;i=sourceNext[i]){auto s=sources[i];if(s.kind!=kind||(kind&&s.id!=id)||incoming>s.line+1)continue;if(s.newPc!=now.reg.pc||old.regValue(s.oldReg)!=now.regValue(s.newReg))return false;oldSource[s.cell][s.byte]=old.regValue(s.oldReg);newSource[s.cell][s.byte]=now.regValue(s.newReg);++sourceChecks;}return true;}
 bool boundary(){for(unsigned i=0;i<cells.size();++i){auto c=cells[i];unsigned a=0,b=0;for(unsigned j=0;j<c.width;++j){a|=(c.virt?oldSource[i][j]:old.memory[c.oldAddress+j])<<(j*8);b|=(c.virt?newSource[i][j]:now.memory[c.newAddress+j])<<(j*8);}if(a!=b)return false;if(c.width==2)++wordChecks;}return true;}
 bool hardware(){for(unsigned i=0;i<256;++i){auto a=old.tags[i],b=now.tags[i];if(shared.permission[i]){if(a.identity<0x80000000u||old.memory[0x100+i]!=a.value)return false;continue;}if(a.identity!=b.identity)return false;if(a.identity){if(old.memory[0x100+i]!=a.value||now.memory[0x100+i]!=b.value)return false;}else if(old.memory[0x100+i]!=now.memory[0x100+i])return false;}return true;}
 bool check(unsigned seed,unsigned count){shared={};incoming=serial=0;for(auto&c:oldSource)c={0xa5,0xa5};for(auto&c:newSource)c={0xa5,0xa5};hits.fill(0);initialSp=std::array<unsigned,4>{249,16,127,241}[cases&3];
  for(auto*m:{&old,&now}){m->capture=false;m->valid=true;for(unsigned i=0;i<65536;++i)m->memory[i]=uint8_t((i*29)^(i>>8)^0x73);std::memcpy(m->memory+m->origin,m->image.data(),m->image.size());m->tags.fill({});m->resetCpu();m->clock=0;m->reg.sp=initialSp;m->reg.a=seed^0x56;m->reg.x=(seed>>8)^0x9b;m->reg.y=(count*57)^0xa7;m->setP(0x20|((seed^count)&0xc7));m->memory[0x100+uint8_t(initialSp+1)]=0xff;m->memory[0x100+uint8_t(initialSp+2)]=0xcd;m->memory[0xc100]=seed;m->memory[0xc101]=seed>>8;m->memory[0xc102]=count;m->memory[0xc110]=0x5a;m->memory[0xc111]=0xa5;}
  for(auto s:spans)if(s.poison){std::memset(old.memory+s.oldAddress,0xa5,s.size);std::memset(now.memory+s.newAddress,0xa5,s.size);}
  old.setPc(entries[0]);now.setPc(entries[1]);unsigned po=0,pn=0;bool passed=false;
  for(unsigned step=0;step<3000000;++step){if(old.reg.pc==0xce00||now.reg.pc==0xce00)break;if(!old.valid||!now.valid)return false;
   int ei=callAt[old.reg.pc];if(ei>=0){auto e=erases[ei];if(shared.active||now.reg.pc!=e.begin||!cpu(false)||!source(1,ei))return false;if(!boundary())return false;++boundaries;shared.callerSp=old.reg.sp;old.begin(true,0);old.step();if(old.pushes!=2||old.reg.pc!=e.entry||old.reg.sp!=uint8_t(shared.callerSp-2)||!cpu(true))return false;if(!noLifetime)shared.permission[shared.callerSp]=shared.permission[uint8_t(shared.callerSp-1)]=true;if(old.reg.sp<initialSp)po=std::max(po,initialSp-unsigned(old.reg.sp));shared.active=true;shared.activeId=ei;incoming=e.entryLine+1;++erasedCalls;if(!hardware())return false;continue;}
   ei=retAt[old.reg.pc];if(ei>=0){auto e=erases[ei];if(!shared.active||shared.activeId!=unsigned(ei)||now.reg.pc!=e.end||!cpu(true)||!source(2,ei))return false;if(!boundary())return false;++boundaries;unsigned a=shared.callerSp,b=uint8_t(a-1);if(old.tags[a].identity!=0x80000000u||old.tags[b].identity!=0x80000001u||old.memory[0x100+a]!=(e.call+2)>>8||old.memory[0x100+b]!=uint8_t(e.call+2))return false;old.begin(true,0);old.step();if(old.reg.pc!=e.after||old.reg.sp!=shared.callerSp)return false;shared.active=false;incoming=0;if(!cpu(false)||!hardware())return false;continue;}
   int index=pairAt[old.reg.pc];if(index<0)return false;auto p=pairs[index];if(now.reg.pc!=p.newPc||old.memory[p.oldPc]!=p.op||now.memory[p.newPc]!=p.op||!cpu(shared.active)||!source(0,0))return false;
   if(p.op==0x20){unsigned target=old.memory[p.oldPc+1]|unsigned(old.memory[p.oldPc+2])<<8;bool hook=false;for(auto h:hooks)if(h.oldTarget==target){if(shared.active||(now.memory[p.newPc+1]|unsigned(now.memory[p.newPc+2])<<8)!=h.newTarget)return false;if(h.kind==6)return false;unsigned value=old.reg.a|(h.kind==2?unsigned(old.reg.x)<<8:0);if((h.kind==1||h.kind==2)&&value!=h.value)return false;if(h.kind==3)++hits[h.id];if(h.kind==4&&hits[h.id]!=h.value)return false;if(h.kind==5&&(old.memory[h.address]|unsigned(old.memory[h.address+1])<<8)!=h.value)return false;old.setPc(p.oldPc+3);now.setPc(p.newPc+3);incoming=0;hook=true;passed=h.kind==0;break;}if(passed)break;if(hook)continue;}
   if(p.op==0x20||p.op==0x60){if(!boundary())return false;++boundaries;}if(p.op==0x20)++serial;shared.pairPermission=shared.permission;old.begin(false,serial);now.begin(false,serial);old.step();now.step();
   if(injectStack&&shared.active&&!injected&&p.op==0xad){
    injected=true;unsigned savePc=now.reg.pc,a=now.reg.a,x=now.reg.x,y=now.reg.y,flags=now.getP(),sp=now.reg.sp;auto events=now.events;unsigned scratch=0x0200;auto one=now.memory[scratch],two=now.memory[scratch+1];now.memory[scratch]=0x48;now.memory[scratch+1]=0x68;now.setPc(scratch);for(unsigned k=0;k<2;++k){now.begin(false,serial);now.step();events.insert(events.end(),now.events.begin(),now.events.end());}now.memory[scratch]=one;now.memory[scratch+1]=two;now.setPc(savePc);now.events=events;bool raw=now.reg.a==a&&now.reg.x==x&&now.reg.y==y&&now.getP()==flags&&now.reg.sp==sp;std::fprintf(stderr,"real PHA/PLA injection raw CPU equal=%u physical events=%zu\n",raw,events.size());if(!raw)return false;
   }
   if(!old.valid||!now.valid||old.events!=now.events){std::fprintf(stderr,"event mismatch op=%02x valid=%u/%u\n",p.op,old.valid,now.valid);for(auto e:old.events)std::fprintf(stderr," old %04x %u %u\n",e.address,e.value,e.write);for(auto e:now.events)std::fprintf(stderr," new %04x %u %u\n",e.address,e.value,e.write);return false;}
   for(auto e:old.events)if(e.write&&e.address>=0x100&&e.address<0x200)shared.permission[e.address-0x100]=false;
   if(!hardware())return false;if(p.op==0x20&&(old.pushes!=2||now.pushes!=2))return false;incoming=0;
   if(p.targetLine>=0&&(p.op==0x20||p.op==0x4c||old.reg.pc!=p.oldPc+p.width))incoming=p.targetLine+1;
   if(old.reg.sp<initialSp)po=std::max(po,initialSp-unsigned(old.reg.sp));if(now.reg.sp<initialSp)pn=std::max(pn,initialSp-unsigned(now.reg.sp));++pairedInstructions;
  }
  if(shared.active||!old.valid||!now.valid||!passed||old.reg.sp!=now.reg.sp||!cpu(false)||!hardware())return false;
  for(auto s:spans)if(std::memcmp(old.memory+s.oldAddress,now.memory+s.newAddress,s.size))return false;unsigned top=std::max(old.end,now.end);if(old.origin!=now.origin||std::memcmp(old.memory,now.memory,256)||std::memcmp(old.memory+0x200,now.memory+0x200,old.origin-0x200)||std::memcmp(old.memory+top,now.memory+top,65536-top))return false;
  ++cases;oldCycles+=old.clock;newCycles+=now.clock;peakOld=std::max(peakOld,po);peakNew=std::max(peakNew,pn);return true;
 }
};
int main(int argc,char**argv){if(argc!=4&&argc!=5)return 2;Proof p;if(argc==5){p.noLifetime=std::string(argv[4])=="no-lifetime";p.injectStack=std::string(argv[4])=="extra-stack";}if(!p.old.load(argv[1])||!p.now.load(argv[2])||!p.initialize(argv[3]))return 3;for(unsigned seed=0;seed<8;++seed)if(!p.check(seed,1)){std::fprintf(stderr,"corpus bisimulation failed case=%u oldPC=%04x newPC=%04x active=%u oldSP=%u newSP=%u A=%u/%u X=%u/%u Y=%u/%u P=%u/%u valid=%u/%u\n",seed,p.old.reg.pc,p.now.reg.pc,p.shared.active,p.old.reg.sp,p.now.reg.sp,p.old.reg.a,p.now.reg.a,p.old.reg.x,p.now.reg.x,p.old.reg.y,p.now.reg.y,p.old.getP(),p.now.getP(),p.old.valid,p.now.valid);return 5;}

 std::printf("{\"status\":\"green\",\"cases\":%llu,\"paired_instructions\":%llu,\"actual_source_byte_checks\":%llu,\"full_word_boundary_checks\":%llu,\"logical_boundary_checks\":%llu,\"erased_calls\":%llu,\"cycles\":[%llu,%llu],\"hardware_peaks\":[%u,%u]}\n",p.cases,p.pairedInstructions,p.sourceChecks,p.wordChecks,p.boundaries,p.erasedCalls,p.oldCycles,p.newCycles,p.peakOld,p.peakNew);}
