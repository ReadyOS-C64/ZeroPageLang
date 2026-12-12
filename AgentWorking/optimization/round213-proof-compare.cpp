#include "zeropage_peddle.cpp"
#include <array>
#include <cstdio>
#include <fstream>
#include <iterator>
#include <map>
#include <string>
#include <tuple>
struct Event{unsigned tag,id,byte;uint64_t value;bool operator==(const Event&)const=default;};
struct Span{unsigned before,after,size;};
struct Cell{unsigned address,literal,storeLo,storeHi;};
struct Marker{unsigned pc,line,tag,id,byte,reg;};
struct Edge{unsigned target,line;};
struct OperandRead{unsigned address,group,role;};
struct DynamicStore{unsigned address,byte;};
struct ReadWitness{unsigned address,byte;};
struct Return{unsigned identity=0,value=0;};
class Machine:public ZeroPagePeddleMachine{
public:
 std::map<unsigned,unsigned>dropPushes,dropPops;bool dropActive=false;unsigned savedDropA=0,savedDropSp=0,savedDropGroup=0;uint64_t droppedPairs=0;
 unsigned origin=0,end=0,entry=0,softSp=0,softFp=0,base=0,capacity=0,ip=0,op=0,isp=0,pushes=0,serial=0,incoming=0,initialSp=0;bool valid=true,now=false;
 std::vector<uint8_t>image;std::array<int,65536>canonical{},pointerAt{};std::array<Return,256>returns{};
 std::vector<Cell>cells;std::vector<std::array<unsigned,2>>published;std::vector<std::array<bool,2>>assigned;
 std::map<unsigned,OperandRead>operandReads;std::map<unsigned,DynamicStore>dynamicStores;std::map<unsigned,std::array<int,2>>groupValues;std::map<unsigned,std::array<unsigned,2>>groupHits;
 std::map<unsigned,ReadWitness>readWitnesses;std::map<unsigned,unsigned>ramSources;
 std::map<unsigned,std::vector<Marker>>markers;std::map<unsigned,unsigned>checkpoints;uint64_t rawChecks=0;std::map<unsigned,Edge>edges;std::map<unsigned,unsigned>calls;std::vector<Event>events;int effective=-1;
 bool load(const char*path){std::ifstream f(path,std::ios::binary);std::vector<uint8_t>p{std::istreambuf_iterator<char>(f),{}};if(p.size()<3)return false;origin=p[0]|unsigned(p[1])<<8;image.assign(p.begin()+2,p.end());end=origin+image.size();canonical.fill(-1);pointerAt.fill(-1);return origin>=0x200&&end<=0xc000;}
 uint64_t cpu()const{return unsigned(reg.a)|(uint64_t(reg.x)<<8)|(uint64_t(reg.y)<<16)|(uint64_t(getP())<<24)|(uint64_t(reg.sp)<<32);}
 unsigned canon(unsigned a)const{return canonical[a]<0?a:unsigned(canonical[a]);}
 unsigned value(unsigned r)const{return r==0?reg.a:r==1?reg.x:r==2?reg.y:getP()&1;}
 void publish(unsigned id,unsigned byte,unsigned v){if(id>=cells.size()||byte>1||v!=((cells[id].literal>>(8*byte))&255)){valid=false;return;}assigned[id][byte]=true;published[id][byte]=v;events.push_back({1,id,byte,v});}
 void observe(Marker m){if(m.tag==18){groupValues[m.id][m.byte]=value(m.reg);++groupHits[m.id][m.byte];}
    else if(m.tag==19){auto v=groupValues[m.id];auto hits=groupHits[m.id];if(hits[0]!=1||hits[1]!=1)valid=false;for(unsigned role=0;role<2;++role)events.push_back({18,m.id,role,uint64_t(v[role])});groupValues.erase(m.id);groupHits.erase(m.id);}
    else if(m.tag==13){events.push_back({14,canon(m.reg),m.byte,memory[m.reg]});}
    else if(m.tag==15){auto expected=ramSources.find(m.line);if(expected==ramSources.end()||expected->second!=m.reg)valid=false;events.push_back({16,canon(m.reg),m.byte,memory[m.reg]});events.push_back({2,m.id,m.byte,memory[m.reg]});}
    else if(m.tag==1)publish(m.id,m.byte,value(m.reg));
    else{if(m.tag==11)++rawChecks;if(m.tag==2)if(auto expected=ramSources.find(m.line);expected!=ramSources.end()){if(value(m.reg)!=memory[expected->second])valid=false;events.push_back({16,canon(expected->second),m.byte,value(m.reg)});}events.push_back({m.tag,m.id,m.byte,(m.tag==3||m.tag==11)?cpu():m.tag==12?uint64_t(0):uint64_t(value(m.reg))});}}
 int effectiveRead()const{
  unsigned pc=reg.pc,code=memory[pc],zp=memory[(pc+1)&65535],abs=zp|(unsigned(memory[(pc+2)&65535])<<8);
  if((code&3)==1&&(code&0xe0)!=0x80){switch((code>>2)&7){case 0:{unsigned p=(zp+reg.x)&255;return memory[p]|unsigned(memory[(p+1)&255])<<8;}case 1:return zp;case 2:return -1;case 3:return abs;case 4:return ((memory[zp]|unsigned(memory[(zp+1)&255])<<8)+reg.y)&65535;case 5:return(zp+reg.x)&255;case 6:return(abs+reg.y)&65535;case 7:return(abs+reg.x)&65535;}}
  switch(code){case 0xa6:case 0xa4:case 0x24:case 0xc4:case 0xe4:case 0x06:case 0x26:case 0x46:case 0x66:case 0xc6:case 0xe6:return zp;
   case 0xae:case 0xac:case 0x2c:case 0xcc:case 0xec:case 0x0e:case 0x2e:case 0x4e:case 0x6e:case 0xce:case 0xee:return abs;
   case 0xb6:return(zp+reg.y)&255;case 0xb4:case 0x16:case 0x36:case 0x56:case 0x76:case 0xd6:case 0xf6:return(zp+reg.x)&255;
   case 0xbe:return(abs+reg.y)&65535;case 0xbc:case 0x1e:case 0x3e:case 0x5e:case 0x7e:case 0xde:case 0xfe:return(abs+reg.x)&65535;default:return-1;}
 }
 bool run(const std::array<unsigned,4>&inputs,unsigned count,unsigned index){
  for(unsigned a=0;a<65536;++a)memory[a]=(a*29)^(a>>8)^0x73;std::memcpy(memory+origin,image.data(),image.size());resetCpu();clock=0;setPc(entry);constexpr unsigned contexts[]={16,127,241,249};initialSp=contexts[index&3];reg.sp=initialSp;unsigned seed=inputs[0]|inputs[1]<<8;reg.a=seed^0x56;reg.x=(seed>>8)^0x9b;reg.y=(count*57)^0xa7;setP(0x20|((seed^count)&0xc7));memory[0]=0x2f;memory[1]=0x37;memory[0x100+reg.sp+1]=255;memory[0x100+reg.sp+2]=0xcd;
  for(unsigned i=0;i<4;++i)memory[0xc100+i]=inputs[i];memory[0xc110]=0x5a;memory[0xc111]=0xa5;
  if(softSp){memory[softSp]=memory[softFp]=base&255;memory[softSp+1]=memory[softFp+1]=base>>8;}
  dropActive=false;returns.fill({});events.clear();groupValues.clear();groupHits.clear();serial=0;incoming=0;valid=true;published.assign(cells.size(),{});assigned.assign(cells.size(),{});
  for(unsigned steps=0;steps<1000000&&reg.pc!=0xce00&&valid;++steps){
   if(reg.pc<origin||reg.pc>=end)return false;
   if(auto it=markers.find(reg.pc);it!=markers.end())for(auto m:it->second)if(m.line>=incoming){observe(m);}
   if(auto it=checkpoints.find(reg.pc);it!=checkpoints.end()){events.push_back({11,it->second,0,cpu()});++rawChecks;}
   ip=reg.pc;op=memory[ip];isp=reg.sp;pushes=0;effective=effectiveRead();if(effective>=0&&pointerAt[effective]>=0){std::fprintf(stderr,"actual read aliases removed pointer pc=%04x address=%04x\n",ip,effective);return false;}
   if(op==0x20){unsigned target=memory[ip+1]|unsigned(memory[ip+2])<<8;auto it=calls.find(target);if(it==calls.end())return false;events.push_back({8,it->second,0,cpu()});++serial;}
   else if(op==0x60)events.push_back({9,0,0,cpu()});
   
   if(dropPushes.count(ip)){if(op!=0x48||dropActive)return false;dropActive=true;savedDropA=reg.a;savedDropSp=reg.sp;savedDropGroup=dropPushes[ip];}
   if(dropPops.count(ip)){if(op!=0x68||!dropActive||dropPops[ip]!=savedDropGroup||reg.sp!=((savedDropSp-1)&255)||memory[0x100+savedDropSp]!=savedDropA)return false;}
   unsigned flags=getP();stepInstruction();
   if(dropPushes.count(ip)&&reg.sp!=((savedDropSp-1)&255))return false;
   if(dropPops.count(ip)){if(reg.a!=savedDropA||reg.sp!=savedDropSp)return false;dropActive=false;++droppedPairs;}
   incoming=0;if(op==0x20&&pushes!=2)return false;
   if(auto it=edges.find(ip);it!=edges.end()){
    bool taken=op==0x20||op==0x4c;switch(op){case 0x10:taken=!(flags&0x80);break;case 0x30:taken=flags&0x80;break;case 0x50:taken=!(flags&0x40);break;case 0x70:taken=flags&0x40;break;case 0x90:taken=!(flags&1);break;case 0xb0:taken=flags&1;break;case 0xd0:taken=!(flags&2);break;case 0xf0:taken=flags&2;break;default:break;}
    if(taken){if(reg.pc!=it->second.target)return false;incoming=it->second.line+1;}
   }
  }
  if(!valid||dropActive||reg.pc!=0xce00||reg.sp!=initialSp+2)return false;
  for(unsigned ci=0;ci<cells.size();++ci){if(!assigned[ci][0]||!assigned[ci][1])return false;if(!now&&(memory[cells[ci].address]|unsigned(memory[cells[ci].address+1])<<8)!=cells[ci].literal)return false;}
  if(softSp&&((memory[softSp]|unsigned(memory[softSp+1])<<8)!=base||(memory[softFp]|unsigned(memory[softFp+1])<<8)!=base))return false;
  return true;
 }
protected:
 uint8_t read(peddle::u16 a)override{auto v=ZeroPagePeddleMachine::read(a);
  if(a>=0x100&&a<0x200){
   if(dropPops.count(ip)&&dropActive){if(a<0x100+isp||a>0x100+isp+1)valid=false;}
   else if((op==0x60||op==0x20)&&a==0x100+isp){events.push_back({20,a,0,0});} // Explicit NMOS JSR/RTS free-slot idle access, not consumed return data.
   else{auto t=returns[a-0x100];if(t.identity&&v!=t.value)valid=false;events.push_back({6,a,0,t.identity?uint64_t(256+t.identity):uint64_t(v)});}
  }
  else if(int(a)==effective){if(auto operand=operandReads.find(ip);operand!=operandReads.end()){auto r=operand->second;if(a!=r.address||r.role>1)valid=false;groupValues[r.group][r.role]=v;++groupHits[r.group][r.role];}else if(auto witness=readWitnesses.find(ip);witness!=readWitnesses.end()){if(witness->second.address!=a||witness->second.byte>1)valid=false;events.push_back({14,canon(a),witness->second.byte,v});}else events.push_back({4,canon(a),0,v});}
  else if(a>=0xd000)events.push_back({10,a,0,v});
  return v;
 }
 void write(peddle::u16 a,peddle::u8 v)override{
  if(a>=0x100&&a<0x200&&dropPushes.count(ip)){
   if(op!=0x48||!dropActive||a!=0x100+savedDropSp||v!=savedDropA)valid=false;returns[a-0x100]={};
  }
  else if(a>=0x100&&a<0x200){Return t{};if(op==0x20){unsigned ret=ip+2,expect=pushes?ret&255:ret>>8;if(pushes>=2||a!=0x100+((isp-pushes)&255)||v!=expect)valid=false;t={serial*2+pushes+1,v};++pushes;}returns[a-0x100]=t;events.push_back({7,a,0,t.identity?uint64_t(256+t.identity):uint64_t(v)});}
  else if(auto store=dynamicStores.find(ip);store!=dynamicStores.end()){auto s=store->second;if(a!=s.address||op!=(s.byte?0x8e:0x8d)||v!=value(s.byte))valid=false;}
  else if(pointerAt[a]>=0){unsigned id=pointerAt[a],byte=a-cells[id].address;if(now||byte>1||ip!=(byte?cells[id].storeHi:cells[id].storeLo)||op!=(byte?0x8e:0x8d))valid=false;publish(id,byte,v);}
  else{if(a>=origin&&a<end&&canonical[a]<0)valid=false;events.push_back({5,canon(a),0,v});}
  ZeroPagePeddleMachine::write(a,v);
 }
};
int main(int argc,char**argv){
 if(argc<4)return 2;Machine a,b;b.now=true;if(!a.load(argv[1])||!b.load(argv[2]))return 3;std::ifstream in(argv[3]);unsigned ea,eb,sp,fp,base,capacity,nspan,ncell,nmarker,ncall,nedge,ncheck,ncase;
 if(!(in>>ea>>eb>>sp>>fp>>base>>capacity>>nspan>>ncell>>nmarker>>ncall>>nedge>>ncheck>>ncase))return 4;
 a.entry=ea;b.entry=eb;a.softSp=b.softSp=sp;a.softFp=b.softFp=fp;a.base=b.base=base;a.capacity=b.capacity=capacity;
 std::vector<Span>spans(nspan);for(auto&s:spans){if(!(in>>s.before>>s.after>>s.size))return 4;for(unsigned i=0;i<s.size;++i){if(a.canonical[s.before+i]>=0||b.canonical[s.after+i]>=0)return 4;a.canonical[s.before+i]=b.canonical[s.after+i]=s.before+i;}}
 for(unsigned i=0;i<ncell;++i){Cell c;if(!(in>>c.address>>c.literal>>c.storeLo>>c.storeHi))return 4;a.cells.push_back(c);b.cells.push_back(c);for(unsigned j=0;j<2;++j){if(a.pointerAt[c.address+j]>=0)return 4;a.pointerAt[c.address+j]=i;}}
 for(unsigned i=0;i<nmarker;++i){unsigned phase;Marker m;if(!(in>>phase>>m.pc>>m.line>>m.tag>>m.id>>m.byte>>m.reg)||phase>1)return 4;(phase?b:a).markers[m.pc].push_back(m);}
 for(unsigned i=0;i<ncall;++i){unsigned old,now,id;if(!(in>>old>>now>>id))return 4;a.calls[old]=b.calls[now]=id;}
 for(unsigned i=0;i<nedge;++i){unsigned phase,pc;Edge e;if(!(in>>phase>>pc>>e.target>>e.line)||phase>1)return 4;(phase?b:a).edges[pc]=e;}
 for(unsigned i=0;i<ncheck;++i){unsigned phase,pc,line;if(!(in>>phase>>pc>>line)||phase>1)return 4;(phase?b:a).checkpoints[pc]=line;}
 unsigned nWitness,nRam;if(!(in>>nWitness))return 4;for(unsigned i=0;i<nWitness;++i){unsigned pc;ReadWitness v;if(!(in>>pc>>v.address>>v.byte))return 4;if(a.readWitnesses.count(pc))return 4;a.readWitnesses[pc]=v;}
 unsigned taggedReads=0;for(const auto&[pc,v]:a.readWitnesses){(void)pc;(void)v;++taggedReads;}if(taggedReads!=nWitness)return 4;
 if(!(in>>nRam))return 4;for(unsigned i=0;i<nRam;++i){unsigned phase,line,address;if(!(in>>phase>>line>>address)||phase>1)return 4;auto&m=phase?b:a;if(m.ramSources.count(line))return 4;m.ramSources[line]=address;}
 unsigned nOperands,nDynamic;if(!(in>>nOperands))return 4;for(unsigned i=0;i<nOperands;++i){unsigned ph,pc;OperandRead r;if(!(in>>ph>>pc>>r.address>>r.group>>r.role)||ph>1)return 4;(ph?b:a).operandReads[pc]=r;}
 if(!(in>>nDynamic))return 4;for(unsigned i=0;i<nDynamic;++i){unsigned pc;DynamicStore r;if(!(in>>pc>>r.address>>r.byte)||r.byte>1)return 4;a.dynamicStores[pc]=r;}
 unsigned nDrop;if(!(in>>nDrop))return 4;for(unsigned i=0;i<nDrop;++i){unsigned push,pop,group;if(!(in>>push>>pop>>group))return 4;a.dropPushes[push]=group;a.dropPops[pop]=group;}
 uint64_t cyclesA=0,cyclesB=0,events=0;for(unsigned index=0;index<ncase;++index){std::array<unsigned,4>input;unsigned count,expected;if(!(in>>input[0]>>input[1]>>input[2]>>input[3]>>count>>expected))return 4;
  if(!a.run(input,count,index)||!b.run(input,count,index)){std::fprintf(stderr,"run guard index=%u old/new valid=%u/%u\n",index,a.valid,b.valid);return 5;}
  unsigned av=a.memory[0xc110]|unsigned(a.memory[0xc111])<<8,bv=b.memory[0xc110]|unsigned(b.memory[0xc111])<<8;
  if(a.cpu()!=b.cpu()||av!=expected||bv!=expected||a.events!=b.events){unsigned mismatch=0;while(mismatch<a.events.size()&&mismatch<b.events.size()&&a.events[mismatch]==b.events[mismatch])++mismatch;std::fprintf(stderr,"mismatch index=%u output=%u/%u expected=%u rawCPU=%u event=%u sizes=%zu/%zu\n",index,av,bv,expected,a.cpu()==b.cpu(),mismatch,a.events.size(),b.events.size());if(mismatch<a.events.size()){auto e=a.events[mismatch];std::fprintf(stderr,"old event %u %u %u %llu\n",e.tag,e.id,e.byte,(unsigned long long)e.value);}if(mismatch<b.events.size()){auto e=b.events[mismatch];std::fprintf(stderr,"new event %u %u %u %llu\n",e.tag,e.id,e.byte,(unsigned long long)e.value);}return 6;}
  for(auto s:spans)if(std::memcmp(a.memory+s.before,b.memory+s.after,s.size))return 7;
  for(unsigned addr=0;addr<65536;++addr){if(addr>=0x100&&addr<0x200){if(addr<=0x100+a.initialSp)continue;auto x=a.returns[addr-0x100],y=b.returns[addr-0x100];if(x.identity!=y.identity)return 8;if(x.identity){if(a.memory[addr]!=x.value||b.memory[addr]!=y.value)return 8;}else if(a.memory[addr]!=b.memory[addr])return 8;continue;}if((addr>=a.origin&&addr<a.end)||(addr>=b.origin&&addr<b.end))continue;if(a.memory[addr]!=b.memory[addr])return 9;}
  cyclesA+=a.clock;cyclesB+=b.clock;events+=a.events.size();
 }
 std::printf("{\"status\":\"green\",\"pairs\":%u,\"pointer_cells\":%u,\"ordered_actual_events\":%llu,\"cycles\":[%llu,%llu],\"raw_retained_instruction_checks\":%llu}\n",ncase,ncell,(unsigned long long)events,(unsigned long long)cyclesA,(unsigned long long)cyclesB,(unsigned long long)a.rawChecks);
 return 0;
}
