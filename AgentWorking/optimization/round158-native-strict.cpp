#include "zeropage_peddle.cpp"
#include <array>
#include <cstdio>
#include <fstream>
#include <iterator>
#include <algorithm>
struct Span { unsigned oldAddress,newAddress,size; };
struct Frame { std::string name;unsigned oldEntry,newEntry,size,scratch,width; };
struct Event { unsigned address,value;bool write;bool operator==(const Event&)const=default; };
struct Activation { unsigned frame,base;bool operator==(const Activation&)const=default; };
class Probe:public ZeroPagePeddleMachine {
public:
 unsigned origin=0,end=0,peak=0,initialSp=0,initialFp=0,arenaBase=0,arenaSize=0;std::vector<uint8_t> image;std::array<uint8_t,65536> seeded{};
 std::array<unsigned,256> owner{};std::array<bool,256> dead{};std::vector<Event> bus;std::vector<Activation> activations;
 bool load(const char*path){std::ifstream f(path,std::ios::binary);std::vector<uint8_t> p((std::istreambuf_iterator<char>(f)),{});if(p.size()<3)return false;origin=p[0]|unsigned(p[1])<<8;end=origin+p.size()-2;if(end>=0xc000)return false;image.assign(p.begin()+2,p.end());for(unsigned i=0;i<65536;++i)seeded[i]=(i*29)^(i>>8)^0x73;seeded[0]=0x2f;seeded[1]=0x37;return true;}
 bool run(unsigned entry,unsigned parameter,unsigned seed,unsigned count,unsigned workload,unsigned index,const std::vector<Span>&spans,const std::vector<Frame>&frames,bool current,unsigned softSp,unsigned softFp,unsigned base,unsigned capacity,unsigned prefix){
  std::memcpy(memory,seeded.data(),65536);std::memcpy(memory+origin,image.data(),image.size());for(auto s:spans)std::memset(memory+(current?s.newAddress:s.oldAddress),0xa5,s.size);owner.fill(0);dead.fill(false);bus.clear();activations.clear();resetCpu();clock=0;setPc(entry);constexpr unsigned contexts[]={16,127,241,249};unsigned sp=contexts[index&3];reg.sp=sp;reg.a=seed^0x56;reg.x=(seed>>8)^0x9b;reg.y=(count*57)^0xa7;setP(0x20|((seed^count)&0xc7));memory[0x100+sp+1]=0xff;memory[0x100+sp+2]=0xcd;
  arenaBase=base;arenaSize=capacity;initialSp=base+prefix;initialFp=initialSp;if(softSp){memory[softSp]=initialSp;memory[softSp+1]=initialSp>>8;memory[softFp]=initialFp;memory[softFp+1]=initialFp>>8;}
  if(parameter){memory[parameter]=seed;if(workload!=13&&workload!=14)memory[parameter+1]=seed>>8;}else{memory[0xc100]=seed;memory[0xc101]=seed>>8;memory[0xc102]=workload?count:(seed^(seed>>8)^count)&255;if(!workload)memory[0xc103]=count;memory[0xc110]=0x5a;memory[0xc111]=0xa5;}
  peak=0;
  for(unsigned i=0;i<200000&&reg.pc!=0xce00;++i){if(reg.pc<origin||reg.pc>=end)return false;
   for(unsigned fi=0;fi<frames.size();++fi){auto f=frames[fi];if(reg.pc!=(current?f.newEntry:f.oldEntry))continue;unsigned fp=memory[softFp]|unsigned(memory[softFp+1])<<8,top=memory[softSp]|unsigned(memory[softSp+1])<<8;
    if(fp<initialSp||fp+f.size>base+capacity||top!=fp+f.size)return false;
    activations.push_back({fi,fp});
    // Reuse replaces every old cell role; saved-FP links are never scratch.
    if(fp>=initialSp+2)for(unsigned a=fp-2;a<fp;++a){owner[a-base]=0;dead[a-base]=false;}
    for(unsigned off=0;off<f.size;++off){owner[fp+off-base]=(fi+1)*256+off;dead[fp+off-base]=f.width&&off>=f.scratch&&off<f.scratch+f.width;}
   }
   stepInstruction();if(reg.sp<sp)peak=std::max(peak,sp-unsigned(reg.sp));
  }
  if(reg.pc!=0xce00||reg.sp!=sp+2)return false;
  if(softSp&&((memory[softSp]|unsigned(memory[softSp+1])<<8)!=initialSp||(memory[softFp]|unsigned(memory[softFp+1])<<8)!=initialFp))return false;
  for(unsigned a=sp+1;a<256;++a)if(memory[0x100+a]!=(a==sp+1?0xff:a==sp+2?0xcd:seeded[0x100+a]))return false;
  if(softSp)for(unsigned a=base;a<initialSp;++a)if(memory[a]!=seeded[a])return false;
  return true;
 }
 bool sameRam(const Probe&o,const std::vector<Span>&spans,unsigned&exceptions)const{
  unsigned top=std::max(end,o.end);if(origin!=o.origin||std::memcmp(memory,o.memory,256)||std::memcmp(memory+0x200,o.memory+0x200,origin-0x200)||activations!=o.activations)return false;
  for(auto s:spans)if(std::memcmp(memory+s.oldAddress,o.memory+s.newAddress,s.size))return false;
  if(arenaSize==0)return !std::memcmp(memory+top,o.memory+top,65536-top);if(top>arenaBase||arenaBase!=o.arenaBase||arenaSize!=o.arenaSize||std::memcmp(memory+top,o.memory+top,arenaBase-top)||std::memcmp(memory+arenaBase+arenaSize,o.memory+arenaBase+arenaSize,65536-arenaBase-arenaSize))return false;for(unsigned offset=0;offset<arenaSize;++offset){unsigned address=arenaBase+offset;if(memory[address]!=o.memory[address]){if(!dead[offset]||!o.dead[offset]||owner[offset]!=o.owner[offset]||address<initialSp||address<o.initialSp)return false;++exceptions;}}
  return true;
 }
protected:
 peddle::u8 read(peddle::u16 a)override{auto v=ZeroPagePeddleMachine::read(a);if(a>=0xc100&&a<0xc120)bus.push_back({a,v,false});return v;}
 void write(peddle::u16 a,peddle::u8 v)override{if(a>=0xc100&&a<0xc120)bus.push_back({a,v,true});ZeroPagePeddleMachine::write(a,v);}
};
unsigned oracle(unsigned mode,unsigned seed,unsigned count,unsigned literal){if(mode>=10)return mode==11?(seed-literal)&65535:mode==12?(literal-seed)&65535:mode==13?((seed&255)+literal)&255:mode==14?((seed&255)+literal)&65535:(seed+literal)&65535;uint64_t value=seed;if(mode==0){unsigned sample=(seed^(seed>>8)^count)&255;for(unsigned i=0;i<count;++i){unsigned n=(sample+9*i)&255;value+=n<64?3:n<160?256:512;}}else if(mode==1){value+=uint64_t(count)*0x8103+uint64_t(count)*(count-1)/2;}else{value=count<16?uint64_t(seed)<<count:0;for(unsigned i=0;i<count;++i){unsigned e=count-1-i;if(e<16)value+=uint64_t(9*i+0x305)<<e;}}return value&65535;}
int main(int argc,char**argv){if(argc!=4)return 2;Probe old,now;if(!old.load(argv[1])||!now.load(argv[2]))return 3;unsigned oe,ne,op,np,mode,literal,os,of,ns,nf,base,capacity,prefix,spanCount,frameCount;std::ifstream in(argv[3]);if(!(in>>oe>>ne>>op>>np>>mode>>literal>>os>>of>>ns>>nf>>base>>capacity>>prefix>>spanCount>>frameCount))return 4;if(capacity>256||prefix>capacity)return 4;std::vector<Span>spans(spanCount);for(auto&s:spans)if(!(in>>s.oldAddress>>s.newAddress>>s.size))return 4;std::vector<Frame>frames(frameCount);for(auto&f:frames)if(!(in>>f.name>>f.oldEntry>>f.newEntry>>f.size>>f.scratch>>f.width))return 4;uint64_t cases=0,oldCycles=0,newCycles=0,exceptions=0;unsigned peakOld=0,peakNow=0,maxExceptions=0;long long minGain=INT64_MAX,maxGain=INT64_MIN;
 auto check=[&](unsigned seed,unsigned count){unsigned differences=0;if(!old.run(oe,op,seed,count,mode,cases,spans,frames,false,os,of,base,capacity,prefix)||!now.run(ne,np,seed,count,mode,cases,spans,frames,true,ns,nf,base,capacity,prefix)){std::fprintf(stderr,"execution guard seed=%u count=%u\n",seed,count);return false;}unsigned result=op?now.reg.a|unsigned(now.reg.x)<<8:now.memory[0xc110]|unsigned(now.memory[0xc111])<<8,expected=oracle(mode,seed,count,literal);
 if(result!=expected||old.reg.a!=now.reg.a||old.reg.x!=now.reg.x||old.reg.y!=now.reg.y||old.reg.sp!=now.reg.sp||old.getP()!=now.getP()||old.bus!=now.bus||!old.sameRam(now,spans,differences)||now.peak>old.peak){std::fprintf(stderr,"mismatch seed=%u count=%u A=%u/%u X=%u/%u Y=%u/%u P=%u/%u result=%u expected=%u\n",seed,count,old.reg.a,now.reg.a,old.reg.x,now.reg.x,old.reg.y,now.reg.y,old.getP(),now.getP(),result,expected);return false;}++cases;oldCycles+=old.clock;newCycles+=now.clock;exceptions+=differences;maxExceptions=std::max(maxExceptions,differences);peakOld=std::max(peakOld,old.peak);peakNow=std::max(peakNow,now.peak);auto gain=static_cast<long long>(old.clock)-static_cast<long long>(now.clock);minGain=std::min(minGain,gain);maxGain=std::max(maxGain,gain);return true;};
 for(unsigned seed=0;seed<65536;++seed)if(!check(seed,1))return 5;
 if(!op){constexpr unsigned edges[]={0,1,2,127,128,254,255,256,257,511,0x7fff,0x8000,0x80ff,0xff00,0xfffe,0xffff};for(unsigned seed:edges)for(unsigned count=0;count<256;++count)if(!check(seed,count))return 6;}
 std::printf("{\"cases\":%llu,\"binary_oracles\":%llu,\"cycles\":[%llu,%llu],\"gain_range\":[%lld,%lld],\"peak\":[%u,%u],\"dead_scratch_byte_differences\":%llu,\"max_dead_scratch_bytes\":%u}\n",(unsigned long long)cases,(unsigned long long)cases,(unsigned long long)oldCycles,(unsigned long long)newCycles,minGain,maxGain,peakOld,peakNow,(unsigned long long)exceptions,maxExceptions);}
