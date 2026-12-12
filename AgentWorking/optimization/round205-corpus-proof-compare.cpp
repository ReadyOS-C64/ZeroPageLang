#include "zeropage_peddle.cpp"
#include <array>
#include <cstdio>
#include <fstream>
#include <iterator>
#include <map>
#include <string>
struct Event {unsigned address,value;bool write;bool operator==(const Event&)const=default;};
struct Span{unsigned a,b,size;};
struct Step{unsigned a,b,endA,endB,nA,nB;int group;};
struct Group{unsigned width;std::array<unsigned,2>leftA{},leftB{};std::array<int,2>rightAddress{};std::array<unsigned,2>literal{};};
struct Return{unsigned identity=0,value=0;};
class Machine:public ZeroPagePeddleMachine{
 public:
 bool initialized=false;unsigned origin,end,initialSp,ip,op,isp,pushes,serial=0;bool valid=true;
 std::vector<uint8_t>image;std::array<int,65536>canonical;std::array<Return,256>returns{};std::vector<Event>events;std::vector<std::pair<unsigned,unsigned>>dataReads;
 bool load(const char*path){std::ifstream in(path,std::ios::binary);std::vector<uint8_t>p{std::istreambuf_iterator<char>(in),{}};if(p.size()<3)return false;origin=p[0]|unsigned(p[1])<<8;image.assign(p.begin()+2,p.end());end=origin+image.size();canonical.fill(-1);return origin>=0x200&&end<0xa000;}
 void initialize(unsigned entry,unsigned seed,unsigned count,unsigned index,bool backend,unsigned left,unsigned right,unsigned flags){
  if(!backend||!initialized){for(unsigned a=0;a<65536;++a)memory[a]=(a*29)^(a>>8)^0x73;std::memcpy(memory+origin,image.data(),image.size());initialized=true;}resetCpu();clock=0;setPc(entry);constexpr unsigned contexts[]={16,127,241,249};initialSp=contexts[index&3];reg.sp=initialSp;reg.a=backend?right&255:seed^0x56;reg.x=backend?right>>8:(seed>>8)^0x9b;reg.y=(seed^count*57)^0xa7;setP(backend?flags:0x20|((seed^count)&0xc7));memory[0x100+reg.sp+1]=255;memory[0x100+reg.sp+2]=0xcd;memory[0xc100]=seed;memory[0xc101]=seed>>8;memory[0xc102]=count;memory[0xc110]=0x5a;memory[0xc111]=0xa5;memory[0]=0x2f;memory[1]=0x37;returns.fill({});serial=0;valid=true;
 }
 void step(){ip=reg.pc;op=memory[ip];isp=reg.sp;pushes=0;if(op==0x20)++serial;stepInstruction();if(op==0x20&&pushes!=2)valid=false;}
 unsigned address(unsigned a)const{if(canonical[a]>=0)return canonical[a];return a;}
 uint8_t read(peddle::u16 a)override{
  auto v=ZeroPagePeddleMachine::read(a);
  if(a>=0x100&&a<0x200){auto t=returns[a-0x100];if(t.identity&&v!=t.value)valid=false;events.push_back({a,t.identity?256+t.identity:unsigned(v),false});}
  else if(canonical[a]>=0){events.push_back({address(a),v,false});dataReads.push_back({a,v});}
  else if(a<origin||a>=end)events.push_back({a,v,false});
  return v;
 }
 void write(peddle::u16 a,peddle::u8 v)override{
  unsigned value=v;
  if(a>=0x100&&a<0x200){Return t{};
   if(op==0x20){unsigned ret=(ip+2)&65535,expect=pushes?ret&255:ret>>8;if(pushes>=2||a!=0x100+((isp-pushes)&255)||v!=expect)valid=false;t={serial*2+pushes+1,v};++pushes;}
   returns[a-0x100]=t;if(t.identity)value=256+t.identity;
  }else if(a>=origin&&a<end&&canonical[a]<0)valid=false;
  events.push_back({address(a),value,true});ZeroPagePeddleMachine::write(a,v);
 }
};
bool cpu(const Machine&a,const Machine&b){return a.reg.a==b.reg.a&&a.reg.x==b.reg.x&&a.reg.y==b.reg.y&&a.reg.sp==b.reg.sp&&a.getP()==b.getP();}
unsigned oracle(unsigned mode,unsigned seed,unsigned count){unsigned value=seed;
 if(mode==1)return (seed+count*0x8103u+count*(count-1)/2)&65535;
 if(mode==2){for(unsigned i=0;i<count;++i)value=(2*value+9*i+0x305)&65535;return value;}
 if(mode==3){unsigned sample=seed>>8;value=seed&255;for(unsigned i=0;i<count;++i){unsigned x=(sample+9*i)&255;value=(value+x+(x<128?40:54))&255;}return value;}
 return 0;
}
int main(int argc,char**argv){
 if(argc<4)return 2;Machine a,b;if(!a.load(argv[1])||!b.load(argv[2]))return 3;
 unsigned ea,eb,ns,ng,nsp,mode,backend,la,lb,width,full;std::ifstream in(argv[3]);if(!(in>>ea>>eb>>ns>>ng>>nsp>>mode>>backend>>la>>lb>>width>>full))return 4;
 std::vector<Span>spans(nsp);for(auto&s:spans){if(!(in>>s.a>>s.b>>s.size))return 4;for(unsigned k=0;k<s.size;++k){if(a.canonical[s.a+k]>=0||b.canonical[s.b+k]>=0)return 4;a.canonical[s.a+k]=b.canonical[s.b+k]=s.a+k;}}
 std::map<unsigned,Step>steps;for(unsigned i=0;i<ns;++i){Step s;if(!(in>>s.a>>s.b>>s.endA>>s.endB>>s.nA>>s.nB>>s.group)||steps.count(s.a))return 4;steps[s.a]=s;}
 std::vector<Group>groups(ng);for(auto&g:groups){if(!(in>>g.width)||g.width<1||g.width>2)return 4;for(unsigned k=0;k<g.width;++k)if(!(in>>g.leftA[k]>>g.leftB[k]>>g.rightAddress[k]>>g.literal[k]))return 4;}
 struct Hook{unsigned kind,first,second;};std::map<unsigned,Hook>hooksA,hooksB;unsigned hookCount;if(!(in>>hookCount))return 4;for(unsigned i=0;i<hookCount;++i){unsigned a,b;Hook h;if(!(in>>a>>b>>h.kind>>h.first>>h.second))return 4;hooksA[a]=hooksB[b]=h;}
 bool corrupt=argc>4;uint64_t pairs=0,groupChecks=0,cpuChecks=0,reads=0,cycles[2]={};
 auto run=[&](unsigned seed,unsigned count,unsigned left,unsigned right,unsigned p)->bool{
  a.initialize(ea,seed,count,pairs,backend,left,right,p);b.initialize(eb,seed,count,pairs,backend,left,right,p);
  if(backend){a.memory[la]=b.memory[lb]=left&255;if(width==2)a.memory[la+1]=b.memory[lb+1]=left>>8;}
  std::map<unsigned,unsigned>hits;
  for(unsigned guard=0;a.reg.pc!=0xce00&&guard<1000000;++guard){
   auto it=steps.find(a.reg.pc);if(it==steps.end()||b.reg.pc!=it->second.b||!cpu(a,b)){std::fprintf(stderr,"alignment/cpu seed=%u count=%u pc=%04x/%04x\n",seed,count,a.reg.pc,b.reg.pc);return false;}
   auto s=it->second;++cpuChecks;a.events.clear();b.events.clear();a.dataReads.clear();b.dataReads.clear();
   if(s.group<0&&a.memory[s.a]==0x20){unsigned at=a.memory[s.a+1]|unsigned(a.memory[s.a+2])<<8,bt=b.memory[s.b+1]|unsigned(b.memory[s.b+2])<<8;auto h=hooksA.find(at);if(h!=hooksA.end()){
    auto other=hooksB.find(bt);if(other==hooksB.end()||h->second.kind!=other->second.kind||h->second.first!=other->second.first||h->second.second!=other->second.second)return false;auto v=h->second;
    if(v.kind==1&&(a.reg.a!=v.first||b.reg.a!=v.first))return false;
    if(v.kind==2&&((a.reg.a|unsigned(a.reg.x)<<8)!=v.first||(b.reg.a|unsigned(b.reg.x)<<8)!=v.first))return false;
    if(v.kind==3)++hits[v.first];
    if(v.kind==4&&hits[v.first]!=v.second)return false;
    if(v.kind==5&&((a.memory[v.first]|unsigned(a.memory[(v.first+1)&65535])<<8)!=v.second||(b.memory[v.first]|unsigned(b.memory[(v.first+1)&65535])<<8)!=v.second))return false;
    if(v.kind<1||v.kind>6)return false;
    a.setPc(s.a+3);b.setPc(s.b+3);continue;
   }}
   std::vector<std::pair<unsigned,unsigned>>expectA,expectB;
   if(s.group>=0){auto g=groups.at(s.group);std::array<unsigned,2>v{};
    for(unsigned k=0;k<g.width;++k){unsigned av=k?a.reg.x:a.reg.a,bv=k?b.reg.x:b.reg.a;v[k]=g.rightAddress[k]<0?g.literal[k]:a.memory[g.rightAddress[k]];
     if(av!=v[k]||bv!=v[k]||a.memory[g.leftA[k]]!=b.memory[g.leftB[k]]){std::fprintf(stderr,"operand witness mismatch seed=%u byte=%u\n",seed,k);return false;}}
    if(g.width==2)expectA.push_back({g.leftA[1],a.memory[g.leftA[1]]});expectA.push_back({g.leftA[0],a.memory[g.leftA[0]]});
    for(unsigned k=0;k<g.width;++k){if(g.rightAddress[k]>=0)expectA.push_back({unsigned(g.rightAddress[k]),v[k]});expectB.push_back({g.leftB[k],b.memory[g.leftB[k]]});}
    if(corrupt){expectB.front().second^=1;corrupt=false;}
   }
   for(unsigned k=0;k<s.nA;++k)a.step();for(unsigned k=0;k<s.nB;++k)b.step();
   if(!a.valid||!b.valid||!cpu(a,b))return false;
   if(s.group>=0){
    if(a.reg.pc!=s.endA||b.reg.pc!=s.endB||a.dataReads!=expectA||b.dataReads!=expectB){std::fprintf(stderr,"group read-role mismatch rawCPU=%u\n",cpu(a,b));return false;}
    for(auto&m:a.events)if(m.write||m.address<0x200||m.address>=0xa000)return false;
    for(auto&m:b.events)if(m.write||m.address<0x200||m.address>=0xa000)return false;
    ++groupChecks;reads+=expectA.size()+expectB.size();
   }else if(a.events!=b.events){std::fprintf(stderr,"unaltered data/HW event mismatch pc=%04x\n",s.a);return false;}
  }
  if(a.reg.pc!=0xce00||b.reg.pc!=0xce00||!cpu(a,b)||a.reg.sp!=a.initialSp+2)return false;
  for(auto s:spans)if(std::memcmp(a.memory+s.a,b.memory+s.b,s.size))return false;
  for(unsigned address=0;!backend&&address<65536;++address){
   if(address>=0x100&&address<0x200){auto x=a.returns[address-0x100],y=b.returns[address-0x100];if(x.identity!=y.identity)return false;if(x.identity){if(a.memory[address]!=x.value||b.memory[address]!=y.value)return false;}else if(a.memory[address]!=b.memory[address])return false;continue;}
   if(a.canonical[address]>=0||b.canonical[address]>=0||(address>=a.origin&&address<a.end)||(address>=b.origin&&address<b.end))continue;
   if(a.memory[address]!=b.memory[address])return false;
  }
  if(!backend&&mode){unsigned expected=oracle(mode,seed,count),actual=a.memory[0xc110]|unsigned(a.memory[0xc111])<<8;if(actual!=expected){std::fprintf(stderr,"integer oracle seed=%u count=%u expected=%u actual=%u\n",seed,count,expected,actual);return false;}}
  cycles[0]+=a.clock;cycles[1]+=b.clock;++pairs;return true;
 };
 if(backend){
  // Full byte operands/status Cartesian grid. Word high bytes are independent
  // bijections of the supplied low bytes/status, not a 2^32 word-pair grid.
  for(unsigned left=0;left<256;++left)for(unsigned right=0;right<256;++right)for(unsigned p=0;p<256;++p){if((full==0&&right!=((left*37+p*73)&255))||(full==2&&(p&0xb2)))continue;unsigned l=left|(((right*19+p*73)^129)&255)<<8,r=right|(((left*53+p*37)^3)&255)<<8;if(!run(0,0,l,r,p))return 5;}
 }else{
  if(mode==0){for(unsigned seed=0;seed<16;++seed)for(unsigned count=0;count<4;++count)if(!run(seed*4369,count,0,0,0))return 5;}
  else {  for(unsigned seed=0;seed<65536;++seed)if(!run(seed,1,0,0,0))return 5;
  constexpr unsigned edges[]={0,1,127,128,255,256,257,32767,32768,33023,33024,33025,65279,65280,65534,65535};for(auto seed:edges)for(unsigned count=0;count<256;++count)if(!run(seed,count,0,0,0))return 5;}
 }
 std::printf("{\"status\":\"green\",\"pairs\":%llu,\"raw_cpu_boundaries\":%llu,\"group_checks\":%llu,\"actual_operand_reads\":%llu,\"cycles\":[%llu,%llu]}\n",(unsigned long long)pairs,(unsigned long long)cpuChecks,(unsigned long long)groupChecks,(unsigned long long)reads,(unsigned long long)cycles[0],(unsigned long long)cycles[1]);
}
