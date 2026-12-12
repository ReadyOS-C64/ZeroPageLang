#include "zeropage_peddle.cpp"
#include <array>
#include <cstdio>
#include <fstream>
#include <iterator>
#include <algorithm>
struct Span { unsigned oldAddress,newAddress,size; };
struct Function { std::string name;unsigned oldEntry,newEntry,oldParam,newParam,subtract,literal,general; };
class Probe:public ZeroPagePeddleMachine {
public:
 unsigned origin=0,end=0,peak=0;std::vector<uint8_t> image;std::array<uint8_t,65536> seeded{};
 bool load(const char* path){std::ifstream f(path,std::ios::binary);std::vector<uint8_t> p((std::istreambuf_iterator<char>(f)),{});if(p.size()<3)return false;origin=p[0]|unsigned(p[1])<<8;end=origin+p.size()-2;if(end>=0xc000)return false;image.assign(p.begin()+2,p.end());for(unsigned i=0;i<65536;++i)seeded[i]=(i*29)^(i>>8)^0x73;seeded[0]=0x2f;seeded[1]=0x37;return true;}
 bool run(const Function&f,unsigned seed,unsigned d,const std::vector<Span>&spans,bool current,unsigned softSp,unsigned softFp){std::memcpy(memory,seeded.data(),65536);std::memcpy(memory+origin,image.data(),image.size());for(auto s:spans)std::memset(memory+(current?s.newAddress:s.oldAddress),0xa5,s.size);resetCpu();clock=0;setPc(current?f.newEntry:f.oldEntry);constexpr unsigned contexts[]={8,127,241,249};unsigned sp=contexts[seed&3];peak=0;reg.sp=sp;reg.a=seed^0x56;reg.x=(seed>>8)^0x9b;reg.y=(seed*57)^0xa7;setP(0x20|d|(seed&0xc7));memory[0x100+sp+1]=0xff;memory[0x100+sp+2]=0xcd;unsigned parameter=current?f.newParam:f.oldParam;memory[parameter]=seed;memory[parameter+1]=seed>>8;memory[softSp]=0;memory[softSp+1]=0xc8;memory[softFp]=0;memory[softFp+1]=0xc8;
  for(unsigned i=0;i<12000&&reg.pc!=0xce00;++i){if(reg.pc<origin||reg.pc>=end)return false;stepInstruction();if(reg.sp<sp)peak=std::max(peak,sp-unsigned(reg.sp));}if(reg.pc!=0xce00||reg.sp!=sp+2)return false;for(unsigned a=sp+1;a<256;++a)if(memory[0x100+a]!=(a==sp+1?0xff:a==sp+2?0xcd:seeded[0x100+a]))return false;return true;
 }
 bool sameRam(const Probe&o,const std::vector<Span>&spans)const{unsigned top=std::max(end,o.end);if(origin!=o.origin||std::memcmp(memory,o.memory,256)||std::memcmp(memory+0x200,o.memory+0x200,origin-0x200)||std::memcmp(memory+top,o.memory+top,65536-top))return false;for(auto s:spans)if(std::memcmp(memory+s.oldAddress,o.memory+s.newAddress,s.size))return false;return true;}
};
int main(int argc,char**argv){if(argc!=4)return 2;Probe old,now;if(!old.load(argv[1])||!now.load(argv[2]))return 3;unsigned spanCount,count,os,of,ns,nf;std::ifstream plan(argv[3]);if(!(plan>>spanCount>>count>>os>>of>>ns>>nf))return 4;std::vector<Span> spans(spanCount);for(auto&s:spans)if(!(plan>>s.oldAddress>>s.newAddress>>s.size))return 4;std::vector<Function> functions(count);for(auto&f:functions)if(!(plan>>f.name>>f.oldEntry>>f.newEntry>>f.oldParam>>f.newParam>>f.subtract>>f.literal>>f.general))return 4;std::printf("{\"rows\":[");bool first=true;
 for(auto&f:functions){uint64_t cases=0,decimal=0,oracle=0,oldCycles=0,newCycles=0;long long minGain=INT64_MAX,maxGain=INT64_MIN;unsigned peakOld=0,peakNow=0;for(unsigned seed=0;seed<65536;++seed)for(unsigned d:{0,8}){unsigned low=seed&255;bool bcd=(low&15)<=9&&(low>>4)<=9;if(d&&(f.general||(!(f.literal&255)&&!bcd)))continue;
  if(!old.run(f,seed,d,spans,false,os,of)||!now.run(f,seed,d,spans,true,ns,nf)){std::fprintf(stderr,"execution guard %s seed=%u D=%u\n",f.name.c_str(),seed,d);return 5;}
  unsigned result=now.reg.a|(unsigned(now.reg.x)<<8),expected=(f.subtract?seed-f.literal:seed+f.literal)&65535;
  if((!d&&result!=expected)||old.reg.a!=now.reg.a||old.reg.x!=now.reg.x||old.reg.y!=now.reg.y||old.reg.sp!=now.reg.sp||old.getP()!=now.getP()||old.peak!=now.peak||!old.sameRam(now,spans)){std::fprintf(stderr,"mismatch %s seed=%u D=%u A=%u/%u X=%u/%u Y=%u/%u P=%u/%u RAM=%u result=%u expected=%u\n",f.name.c_str(),seed,d,old.reg.a,now.reg.a,old.reg.x,now.reg.x,old.reg.y,now.reg.y,old.getP(),now.getP(),old.sameRam(now,spans),result,expected);return 6;}
  ++cases;if(d)++decimal;else++oracle;oldCycles+=old.clock;newCycles+=now.clock;auto gain=static_cast<long long>(old.clock)-static_cast<long long>(now.clock);minGain=std::min(minGain,gain);maxGain=std::max(maxGain,gain);peakOld=std::max(peakOld,old.peak);peakNow=std::max(peakNow,now.peak);
 }if(!first)std::printf(",");first=false;std::printf("{\"name\":\"%s\",\"cases\":%llu,\"decimal_cases\":%llu,\"binary_oracles\":%llu,\"cycles\":[%llu,%llu],\"gain_range\":[%lld,%lld],\"peak\":[%u,%u]}",f.name.c_str(),(unsigned long long)cases,(unsigned long long)decimal,(unsigned long long)oracle,(unsigned long long)oldCycles,(unsigned long long)newCycles,minGain,maxGain,peakOld,peakNow);}
 std::printf("]}\n");}
