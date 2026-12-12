#include "zeropage_peddle.cpp"
#include <array>
#include <cstdio>
#include <fstream>
#include <iterator>
#include <algorithm>
struct Access { uint16_t address; uint8_t value; bool write; bool operator==(const Access&)const=default; };
struct Section { unsigned oldAddress,newAddress,size; };
class Probe:public ZeroPagePeddleMachine {
public:
 unsigned origin=0,end=0,sp=0,peak=0;std::vector<uint8_t> image;std::array<uint8_t,65536> seeded{};std::vector<Access> bus;
 bool load(const char* path){std::ifstream f(path,std::ios::binary);std::vector<uint8_t> p((std::istreambuf_iterator<char>(f)),{});if(p.size()<3)return false;origin=p[0]|unsigned(p[1])<<8;end=origin+p.size()-2;if(end>=0xc000)return false;image.assign(p.begin()+2,p.end());for(unsigned i=0;i<65536;++i)seeded[i]=(i*29)^(i>>8)^0x73;seeded[0]=0x2f;seeded[1]=0x37;return true;}
 bool run(unsigned entry,unsigned seed,unsigned count,unsigned flags,unsigned workload,unsigned index,const std::vector<Section>& sections,bool current,unsigned parameter,unsigned softSp,unsigned softFp){
  std::memcpy(memory,seeded.data(),65536);std::memcpy(memory+origin,image.data(),image.size());for(auto s:sections)std::memset(memory+(current?s.newAddress:s.oldAddress),0xa5,s.size);resetCpu();clock=0;setPc(entry);constexpr unsigned contexts[]={8,127,241,249};sp=contexts[index&3];peak=0;reg.sp=sp;reg.a=seed^0x56;reg.x=(seed>>8)^0x9b;reg.y=(count*57)^0xa7;setP(flags);memory[0x100+sp+1]=0xff;memory[0x100+sp+2]=0xcd;memory[0xc100]=seed;memory[0xc101]=seed>>8;const unsigned sample=(seed^(seed>>8)^count)&255;memory[0xc102]=workload?count:sample;if(!workload)memory[0xc103]=count;memory[0xc110]=0x5a;memory[0xc111]=0xa5;if(workload>=3)memory[parameter]=count;if(softSp){memory[softSp]=0;memory[softSp+1]=0xc8;memory[softFp]=0;memory[softFp+1]=0xc8;}bus.clear();
  for(unsigned i=0;i<200000&&reg.pc!=0xce00;++i){if(reg.pc<origin||reg.pc>=end)return false;stepInstruction();if(reg.sp<sp)peak=std::max(peak,sp-unsigned(reg.sp));}
  if(reg.pc!=0xce00||reg.sp!=sp+2)return false;
  for(unsigned a=sp+1;a<256;++a){auto expected=a==sp+1?0xff:a==sp+2?0xcd:seeded[0x100+a];if(memory[0x100+a]!=expected)return false;}
  if(memory[0xc100]!=(seed&255)||memory[0xc101]!=(seed>>8)||memory[0xc102]!=(workload?count:sample)||(!workload&&memory[0xc103]!=count))return false;
  for(unsigned a:{0xc0ff,0xc104,0xc10f,0xc112})if(memory[a]!=seeded[a])return false;
  unsigned writes=0;for(auto e:bus)if(e.write){if(e.address!=0xc110+writes)return false;++writes;}return writes==(workload>=3?0:2);
 }
 bool sameRam(const Probe& other,const std::vector<Section>& sections)const{unsigned top=std::max(end,other.end);if(origin!=other.origin||std::memcmp(memory,other.memory,256)||std::memcmp(memory+0x200,other.memory+0x200,origin-0x200)||std::memcmp(memory+top,other.memory+top,65536-top))return false;for(auto s:sections)if(std::memcmp(memory+s.oldAddress,other.memory+s.newAddress,s.size))return false;return true;}
protected:
 peddle::u8 read(peddle::u16 a)override{auto v=ZeroPagePeddleMachine::read(a);if(a>=0xc100&&a<0xc120)bus.push_back({a,v,false});return v;}
 void write(peddle::u16 a,peddle::u8 v)override{if(a>=0xc100&&a<0xc120)bus.push_back({a,v,true});ZeroPagePeddleMachine::write(a,v);}
};
unsigned oracle(unsigned workload,unsigned seed,unsigned count){if(workload>=3)return workload==4?std::min(count,7u):workload==6?std::max(count,250u):count;uint64_t value=seed;if(workload==0){unsigned sample=(seed^(seed>>8)^count)&255;for(unsigned i=0;i<count;++i){unsigned n=(sample+9*i)&255;value+=n<64?3:n<160?256:512;}}else if(workload==1){value+=uint64_t(count)*0x8103+uint64_t(count)*(count-1)/2;}else{value=count<16?uint64_t(seed)<<count:0;for(unsigned i=0;i<count;++i){unsigned e=count-1-i;if(e<16)value+=uint64_t(9*i+0x305)<<e;}}return value&65535;}
int main(int argc,char**argv){if(argc!=4)return 2;Probe old,now;if(!old.load(argv[1])||!now.load(argv[2]))return 3;unsigned oe,ne,workload,count;std::ifstream plan(argv[3]);if(!(plan>>oe>>ne>>workload>>count))return 4;std::vector<Section> sections(count);for(auto&s:sections)if(!(plan>>s.oldAddress>>s.newAddress>>s.size))return 4;unsigned oldParameter=0,newParameter=0;if(workload>=3&&!(plan>>oldParameter>>newParameter))return 4;unsigned oldSp,oldFp,newSp,newFp;if(!(plan>>oldSp>>oldFp>>newSp>>newFp))return 4;uint64_t cases=0,decimal=0,cyclesOld=0,cyclesNow=0,skipped=0;unsigned oldPeak=0,newPeak=0;long long minGain=INT64_MAX,maxGain=0;
 auto check=[&](unsigned seed,unsigned n,unsigned d){unsigned flags=0x20|d|((seed^n)&0xc7);if(!old.run(oe,seed,n,flags,workload,cases,sections,false,oldParameter,oldSp,oldFp)||!now.run(ne,seed,n,flags,workload,cases,sections,true,newParameter,newSp,newFp)){std::fprintf(stderr,"execution guard failed\n");return false;}
  unsigned result=workload>=3?now.reg.a|(unsigned(now.reg.x)<<8):now.memory[0xc110]|unsigned(now.memory[0xc111])<<8;if((!d&&result!=oracle(workload,seed,n))||old.reg.a!=now.reg.a||old.reg.x!=now.reg.x||old.reg.y!=now.reg.y||old.reg.sp!=now.reg.sp||old.getP()!=now.getP()||old.bus!=now.bus||!old.sameRam(now,sections)){std::fprintf(stderr,"state mismatch: A %u/%u X %u/%u Y %u/%u P %u/%u RAM %u bus %u result %u expected %u\n",old.reg.a,now.reg.a,old.reg.x,now.reg.x,old.reg.y,now.reg.y,old.getP(),now.getP(),old.sameRam(now,sections),old.bus==now.bus,result,oracle(workload,seed,n));return false;}
  auto gain=static_cast<long long>(old.clock)-static_cast<long long>(now.clock);minGain=std::min(minGain,gain);maxGain=std::max(maxGain,gain);oldPeak=std::max(oldPeak,old.peak);newPeak=std::max(newPeak,now.peak);cyclesOld+=old.clock;cyclesNow+=now.clock;++cases;if(d)++decimal;return true;};
 for(unsigned seed=0;seed<65536;++seed)for(unsigned d:{0u})if(!check(seed,1,d)){std::fprintf(stderr,"seed=%u count=1 decimal=%u\n",seed,d);return 5;}
 constexpr unsigned edges[]={0,1,2,127,128,254,255,256,257,511,0x7fff,0x8000,0x80ff,0xff00,0xfffe,0xffff};
 for(unsigned seed:edges)for(unsigned n=0;n<256;++n)for(unsigned d:{0u})if(d&&workload==0&&n>=154){++skipped;}else if(!check(seed,n,d)){std::fprintf(stderr,"seed=%u count=%u decimal=%u\n",seed,n,d);return 6;}
 std::printf("{\"excluded_nonterminating_decimal_cases\":%llu,\"cases\":%llu,\"decimal_cases\":%llu,\"cycles\":[%llu,%llu],\"cycle_gain_range\":[%lld,%lld],\"entry_hardware_peak\":[%u,%u]}\n",(unsigned long long)skipped,(unsigned long long)cases,(unsigned long long)decimal,(unsigned long long)cyclesOld,(unsigned long long)cyclesNow,minGain,maxGain,oldPeak,newPeak);
}
