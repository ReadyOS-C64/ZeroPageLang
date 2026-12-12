#include "zeropage_peddle.cpp"
#include <array>
#include <cstdio>
#include <fstream>
#include <iterator>
#include <vector>
struct Function{unsigned entry,count,seed,index,total,factor,bias;};
struct Slice{unsigned a,b,size;};
struct Boundary{unsigned function;bool exit;uint64_t cpu;bool operator==(const Boundary&)const=default;};
struct Hardware{unsigned address,value,kind,op;bool write;bool operator==(const Hardware&)const=default;};
struct Output{unsigned address,value;bool operator==(const Output&)const=default;};
class Source:public ZeroPagePeddleMachine{
public:
 unsigned origin=0,end=0,entry=0,ip=0,op=0,isp=0,ia=0,writesNow=0,entries=0,exits=0,initialSp=0;std::array<Function,3>functions;std::array<bool,65536>allowed{},code{};std::vector<unsigned char>image;
 struct Ret{unsigned pc,sp,id;};std::vector<Ret>returns;struct Tag{bool present=false;unsigned id=0,byte=0,value=0;};std::array<Tag,256>tags;std::vector<Boundary>boundaries;std::vector<Hardware>hardware;std::vector<Output>outputs;
 bool auditing=false,valid=true;unsigned givenSeed=0,givenCount=0,peak=0;uint64_t cycles=0,parameterBytes=0;
 unsigned word(unsigned a)const{return memory[a]|unsigned(memory[a+1])<<8;}
 uint64_t cpu()const{return unsigned(reg.a)|(uint64_t(reg.x)<<8)|(uint64_t(reg.y)<<16)|(uint64_t(getP())<<24)|(uint64_t(reg.sp)<<32);}
 bool load(const char*path){std::ifstream f(path,std::ios::binary);std::vector<unsigned char>v{std::istreambuf_iterator<char>(f),{}};if(v.size()<3)return false;origin=v[0]|unsigned(v[1])<<8;image.assign(v.begin()+2,v.end());end=origin+image.size();return origin==0x801&&end<0x3000;}
 unsigned oracle(const Function&f)const{unsigned s=givenSeed;for(unsigned i=0;i<givenCount;++i)s=(s+f.factor*i+f.bias)&65535;return s;}
 bool parameter(const Function&f){parameterBytes+=3;return memory[f.count]==givenCount&&word(f.seed)==givenSeed;}
 void hw(unsigned address,unsigned value,bool write){auto&t=tags[address-0x100];if(t.present){if(value!=t.value)valid=false;hardware.push_back({address,t.id*2+t.byte,1,op,write});}else hardware.push_back({address,value,0,op,write});}
 bool run(unsigned seed,unsigned count,unsigned flags,unsigned sp){
  auditing=false;for(unsigned a=0;a<65536;++a)memory[a]=(a*29)^(a>>8)^0x73;std::memcpy(memory+origin,image.data(),image.size());resetCpu();clock=0;setP(flags);reg.a=(seed^count^0x56);reg.x=(seed>>8)^0x9b;reg.y=(seed*37+count)^0xa7;reg.sp=sp;setPc(0x3000);memory[0]=0x2f;memory[1]=0x37;
  memory[0xc100]=count;memory[0xc101]=0x83;memory[0xc102]=seed;memory[0xc103]=seed>>8;memory[0x3000]=0x20;memory[0x3001]=entry;memory[0x3002]=entry>>8;memory[0x3003]=0x60;memory[0x100+sp+1]=255;memory[0x100+sp+2]=0xcd;
  returns.clear();returns.push_back({0xcdff,sp+2,0});tags.fill({});boundaries.clear();hardware.clear();outputs.clear();valid=true;entries=exits=peak=0;initialSp=sp;givenSeed=seed;givenCount=count;unsigned calls=0;
  for(unsigned steps=0;steps<200000&&reg.pc!=0xce00&&valid;++steps){
   if(!code[reg.pc]&&reg.pc!=0x3000&&reg.pc!=0x3003)return false;peak=std::max(peak,(sp-unsigned(reg.sp))&255);
   for(unsigned i=0;i<3;++i)if(reg.pc==functions[i].entry){if(entries>=6||i!=entries%3||!parameter(functions[i]))return false;boundaries.push_back({i,false,cpu()});++entries;}
   ip=reg.pc;op=memory[ip];isp=reg.sp;ia=reg.a;writesNow=0;
   if(op==0x20){unsigned target=word(ip+1);if(!code[target])return false;returns.push_back({ip+2,isp,++calls});}
   if(op==0x60){if(returns.empty()||word(0x100+isp+1)!=returns.back().pc)return false;
    for(unsigned i=0;i<3;++i)if(ip>=functions[i].entry&&ip<functions[i].count){ // data immediately follows this source-owned function code
     const auto&f=functions[i];unsigned expected=oracle(f);
     if(exits>=entries||i!=exits%3||!parameter(f)||word(f.index)!=count||word(f.total)!=expected||(unsigned(reg.a)|(unsigned(reg.x)<<8))!=expected)return false;
     boundaries.push_back({i,true,cpu()});++exits;
    }
   }
   if(op==0)return false;unsigned popped=memory[0x100+isp+1];auditing=true;stepInstruction();auditing=false;
   if(op==0x20&&(writesNow!=2||reg.sp!=((isp-2)&255)||word(0x100+reg.sp+1)!=ip+2))return false;
   if(op==0x48&&(writesNow!=1||reg.sp!=((isp-1)&255)))return false;
   if(op==0x68&&(reg.a!=popped||reg.sp!=((isp+1)&255)))return false;
   if(op==0x60){unsigned expected=returns.back().pc+1;if(reg.pc!=expected||reg.sp!=((isp+2)&255))return false;returns.pop_back();}
  }
  if(!valid||reg.pc!=0xce00||reg.sp!=sp+2||entries!=6||exits!=6||!returns.empty()||outputs.size()!=12||memory[0xc100]!=count||memory[0xc101]!=0x83||word(0xc102)!=seed)return false;
  for(unsigned i=0;i<3;++i)if(word(0xc110+2*i)!=oracle(functions[i]))return false;
  cycles+=clock;return true;
 }
protected:
 peddle::u8 read(peddle::u16 address)override{if(auditing){if(address>=0xd000)valid=false;if(address>=0x100&&address<0x200)hw(address,memory[address],false);}return ZeroPagePeddleMachine::read(address);}
 void write(peddle::u16 address,peddle::u8 value)override{
  if(auditing){if(address>=0x100&&address<0x200){auto&t=tags[address-0x100];if(op==0x20){const auto&r=returns.back();unsigned byte=writesNow==0?1:0,expected=(r.pc>>(8*byte))&255;if(writesNow>=2||address!=0x100+((isp-writesNow)&255)||value!=expected)valid=false;t={true,r.id,byte,value};++writesNow;}else if(op==0x48){if(address!=0x100+isp||value!=ia)valid=false;t={};++writesNow;}else valid=false;hw(address,value,true);}
   else if(address>=0xc110&&address<0xc116)outputs.push_back({unsigned(address),unsigned(value)});
   else if(!allowed[address])valid=false;
  }ZeroPagePeddleMachine::write(address,value);
 }
};
unsigned flags(unsigned bits){return 0x20|(bits&7)|((bits&8)<<3)|((bits&16)<<3);}
uint64_t returnYDifferences=0;
bool sameBoundaries(const Source&a,const Source&b){if(a.boundaries.size()!=b.boundaries.size())return false;for(unsigned i=0;i<a.boundaries.size();++i){auto x=a.boundaries[i],y=b.boundaries[i];if(x.function!=y.function||x.exit!=y.exit)return false;if(!x.exit||x.function!=2){if(x.cpu!=y.cpu)return false;}else{if((x.cpu&~(uint64_t(255)<<16))!=(y.cpu&~(uint64_t(255)<<16)))return false;returnYDifferences+=((x.cpu>>16)&255)!=((y.cpu>>16)&255);}}return true;}
int main(int argc,char**argv){if(argc!=4)return 2;Source a,b;if(!a.load(argv[1])||!b.load(argv[2]))return 3;std::ifstream in(argv[3]);for(auto*m:{&a,&b}){if(!(in>>m->entry))return 4;for(auto&f:m->functions)if(!(in>>f.entry>>f.count>>f.seed>>f.index>>f.total>>f.factor>>f.bias))return 4;for(unsigned pass=0;pass<2;++pass){unsigned n;if(!(in>>n))return 4;for(unsigned i=0;i<n;++i){unsigned first,last;if(!(in>>first>>last)||first>last||last>65536)return 4;for(unsigned p=first;p<last;++p)(pass?m->code:m->allowed)[p]=true;}}}
 unsigned n;if(!(in>>n))return 4;std::vector<Slice>slices(n);for(auto&s:slices)if(!(in>>s.a>>s.b>>s.size))return 4;uint64_t pairs=0;
 auto run=[&](unsigned seed,unsigned count,unsigned p){constexpr unsigned contexts[]={16,127,241,249};unsigned sp=contexts[pairs&3];if(!a.run(seed,count,p,sp)||!b.run(seed,count,p,sp)){std::fprintf(stderr,"execution/source failure seed=%u count=%u valid=%u/%u entries=%u/%u exits=%u/%u\n",seed,count,a.valid,b.valid,a.entries,b.entries,a.exits,b.exits);return false;}
  if(a.cpu()!=b.cpu()||!sameBoundaries(a,b)||a.hardware!=b.hardware||a.outputs!=b.outputs||a.peak!=b.peak){std::fprintf(stderr,"raw ABI/hardware/output mismatch seed=%u count=%u cpu=%u boundary=%u hardware=%u output=%u peaks=%u/%u\n",seed,count,a.cpu()==b.cpu(),a.boundaries==b.boundaries,a.hardware==b.hardware,a.outputs==b.outputs,a.peak,b.peak);return false;}
  for(auto s:slices)if(std::memcmp(a.memory+s.a,b.memory+s.b,s.size)){std::fprintf(stderr,"owned data mismatch seed=%u count=%u old=%04x new=%04x size=%u\n",seed,count,s.a,s.b,s.size);return false;}
  for(unsigned p=0x100;p<0x200;++p){auto&x=a.tags[p-0x100];auto&y=b.tags[p-0x100];if(x.present!=y.present)return false;if(x.present){if(a.memory[p]!=x.value||b.memory[p]!=y.value||x.id!=y.id||x.byte!=y.byte)return false;}else if(a.memory[p]!=b.memory[p])return false;}
  for(unsigned p=2;p<256;++p)if(a.memory[p]!=b.memory[p])return false;++pairs;return true;};
 for(unsigned seed=0;seed<65536;++seed)if(!run(seed,1,flags((seed^(seed>>8))&31)))return 5;
 constexpr unsigned seeds[]={0,1,127,128,255,256,257,32767,32768,33023,33024,33025,65279,65280,65534,65535},counts[]={0,1,2,3,7,15,127,254,255};
 for(unsigned seed:seeds)for(unsigned count=0;count<256;++count)if(!run(seed,count,flags((seed^count)&31)))return 5;
 for(unsigned seed:seeds)for(unsigned count:counts)for(unsigned bits=0;bits<32;++bits)if(!run(seed,count,flags(bits)))return 5;
 std::fprintf(stderr,"declared caller-clobbered Y differs at %llu actual helper returns; all other raw boundary bits exact\n",(unsigned long long)returnYDifferences);
 std::printf("{\"status\":\"green\",\"pairs\":%llu,\"physical_sum_calls_per_phase\":%llu,\"full_parameter_bytes_per_phase\":[%llu,%llu],\"actual_cycles\":[%llu,%llu]}\n",(unsigned long long)pairs,(unsigned long long)pairs*6,(unsigned long long)a.parameterBytes,(unsigned long long)b.parameterBytes,(unsigned long long)a.cycles,(unsigned long long)b.cycles);
}
