#include "zeropage_peddle.cpp"
#include <array>
#include <cstdio>
#include <fstream>
#include <iterator>
#include <algorithm>
struct Target {std::string name;unsigned oldEntry,newEntry,param,width,literal,oldSize,newSize,mathOffset,mathSize;};
class Probe:public ZeroPagePeddleMachine {
public:
 unsigned origin=0,end=0,base=0,size=0,scratch=0,scratchSize=0,peak=0,initialP=0,sp=0;bool timed=false,valid=true;
 std::vector<uint8_t>image;std::array<uint8_t,65536>seeded{};std::array<bool,256>written{};
 bool load(const char*path){std::ifstream f(path,std::ios::binary);std::vector<uint8_t>p((std::istreambuf_iterator<char>(f)),{});if(p.size()<3)return false;origin=p[0]|unsigned(p[1])<<8;end=origin+p.size()-2;if(origin<0x200||end>=0xc000)return false;image.assign(p.begin()+2,p.end());for(unsigned a=0;a<65536;++a)seeded[a]=(a*29)^(a>>8)^0x73;seeded[0]=0x2f;seeded[1]=0x37;return true;}
 bool run(const Target&t,bool current,unsigned input,unsigned variant,unsigned fp,unsigned zpSp,unsigned zpFp){
  timed=false;std::memcpy(memory,seeded.data(),65536);std::memcpy(memory+origin,image.data(),image.size());base=fp;size=current?t.newSize:t.oldSize;scratch=t.mathOffset;scratchSize=current?0:t.mathSize;written.fill(false);valid=true;
  resetCpu();clock=0;setPc(current?t.newEntry:t.oldEntry);constexpr unsigned contexts[]={16,127,241,249};sp=contexts[(input+variant)&3];reg.sp=sp;reg.a=input^0x56;reg.x=(input>>8)^(variant*37)^0x9b;reg.y=input^(variant*51)^0xa7;setP(0x20|((input^(variant*0xc7))&0xc7));initialP=getP();memory[0x100+sp+1]=0xff;memory[0x100+sp+2]=0xcd;
  memory[zpSp]=base+size;memory[zpSp+1]=(base+size)>>8;memory[zpFp]=base;memory[zpFp+1]=base>>8;memory[base]=input;if(t.param==2)memory[base+1]=input>>8;
  peak=0;timed=true;
  for(unsigned step=0;step<1000&&reg.pc!=0xce00&&valid;++step){if(reg.pc<origin||reg.pc>=end)return false;stepInstruction();if(reg.sp<sp)peak=std::max(peak,sp-unsigned(reg.sp));}
  timed=false;
  if(!valid||reg.pc!=0xce00||reg.sp!=sp+2||(memory[zpSp]|unsigned(memory[zpSp+1])<<8)!=base+size||(memory[zpFp]|unsigned(memory[zpFp+1])<<8)!=base)return false;
  for(unsigned a=sp+1;a<256;++a)if(memory[0x100+a]!=(a==sp+1?0xff:a==sp+2?0xcd:seeded[0x100+a]))return false;
  return memory[base]==(input&255)&&(t.param==1||memory[base+1]==(input>>8));
 }
 bool sameRam(const Probe&now,unsigned zpSp,unsigned zpFp,unsigned&exceptions)const{
  unsigned top=std::max(end,now.end),frameEnd=base+std::max(size,now.size);if(origin!=now.origin||base!=now.base||top>base||std::memcmp(memory+0x200,now.memory+0x200,origin-0x200)||std::memcmp(memory+top,now.memory+top,base-top)||std::memcmp(memory+frameEnd,now.memory+frameEnd,65536-frameEnd))return false;
  for(unsigned a=0;a<256;++a){if(a==zpSp||a==zpSp+1||a==zpFp||a==zpFp+1)continue;if(memory[a]!=now.memory[a])return false;}
  for(unsigned a=base;a<frameEnd;++a){if(memory[a]==now.memory[a])continue;if(a>=base+scratch&&a<base+scratch+scratchSize&&written[a-base]){++exceptions;continue;}return false;}
  return true;
 }
protected:
 void write(peddle::u16 a,peddle::u8 value)override{
  if(timed){if(a>=0x100&&a<=0x100+sp){}else if(a>=base+scratch&&a<base+scratch+scratchSize&&a<base+size)written[a-base]=true;else valid=false;}
  ZeroPagePeddleMachine::write(a,value);
 }
};
int main(int argc,char**argv){if(argc!=4)return 2;Probe old,now;if(!old.load(argv[1])||!now.load(argv[2]))return 3;unsigned base,capacity,zpSp,zpFp,count,prefixCount;std::ifstream plan(argv[3]);if(!(plan>>base>>capacity>>zpSp>>zpFp>>prefixCount>>count)||capacity>256)return 4;std::vector<unsigned>prefixes(prefixCount);for(auto&p:prefixes)if(!(plan>>p)||p+4>capacity)return 4;std::vector<Target>targets(count);for(auto&t:targets)if(!(plan>>t.name>>t.oldEntry>>t.newEntry>>t.param>>t.width>>t.literal>>t.oldSize>>t.newSize>>t.mathOffset>>t.mathSize))return 4;
 uint64_t total=0;std::printf("{\"rows\":[");bool first=true;
 for(auto&t:targets){uint64_t cases=0,oldCycles=0,newCycles=0,differences=0;long long minGain=INT64_MAX,maxGain=INT64_MIN;unsigned oldPeak=0,newPeak=0,maxDifferences=0;unsigned inputs=t.param==2?65536:256,variants=t.param==2?1:8;
  for(unsigned prefix:prefixes)for(unsigned input=0;input<inputs;++input)for(unsigned variant=0;variant<variants;++variant){
   if(!old.run(t,false,input,variant,base+prefix,zpSp,zpFp)||!now.run(t,true,input,variant,base+prefix,zpSp,zpFp)){std::fprintf(stderr,"guard %s input=%u prefix=%u variant=%u\n",t.name.c_str(),input,prefix,variant);return 5;}
   unsigned mask=t.width==2?65535:255,value=input&(t.param==2?65535:255),literal=t.literal&mask,result=(literal-value)&mask,lo=result&255,sign=t.width==2?0x8000:0x80;
   unsigned flags=(literal>=value?1:0)|(lo==0?2:0)|(lo&0x80)|(((literal^value)&(literal^result)&sign)?0x40:0),actual=now.reg.a|(t.width==2?unsigned(now.reg.x)<<8:0),exceptions=0;
   if(actual!=result||old.reg.a!=now.reg.a||old.reg.x!=now.reg.x||old.reg.y!=now.reg.y||old.getP()!=now.getP()||(now.getP()&0xc3)!=flags||((now.getP()^now.initialP)&~0xc3)||!old.sameRam(now,zpSp,zpFp,exceptions)||now.peak>old.peak){std::fprintf(stderr,"mismatch %s input=%u prefix=%u variant=%u A=%u/%u X=%u/%u Y=%u/%u P=%u/%u expected=%u flags=%u\n",t.name.c_str(),input,prefix,variant,old.reg.a,now.reg.a,old.reg.x,now.reg.x,old.reg.y,now.reg.y,old.getP(),now.getP(),result,flags);std::fprintf(stderr,"initial P=%u peak=%u/%u RAM=%u\n",now.initialP,old.peak,now.peak,old.sameRam(now,zpSp,zpFp,exceptions));for(unsigned a=0;a<65536;++a){if(a>=old.origin&&a<std::max(old.end,now.end))continue;if(a>=0x100&&a<0x200)continue;if(a==zpSp||a==zpSp+1||a==zpFp||a==zpFp+1)continue;if(old.memory[a]!=now.memory[a])std::fprintf(stderr,"diff %04x %u/%u owned=%u written=%u\n",a,old.memory[a],now.memory[a],a>=old.base+old.scratch&&a<old.base+old.scratch+old.scratchSize,a>=old.base&&a<old.base+256?old.written[a-old.base]:0);}return 6;}
   ++cases;oldCycles+=old.clock;newCycles+=now.clock;differences+=exceptions;maxDifferences=std::max(maxDifferences,exceptions);oldPeak=std::max(oldPeak,old.peak);newPeak=std::max(newPeak,now.peak);auto gain=static_cast<long long>(old.clock)-static_cast<long long>(now.clock);minGain=std::min(minGain,gain);maxGain=std::max(maxGain,gain);
  }
  if(!first)std::printf(",");first=false;std::printf("{\"function\":\"%s\",\"cases\":%llu,\"cycles\":[%llu,%llu],\"gain_range\":[%lld,%lld],\"hardware_peak\":[%u,%u],\"dead_scratch_differences\":%llu,\"max_dead_scratch_bytes\":%u}",t.name.c_str(),(unsigned long long)cases,(unsigned long long)oldCycles,(unsigned long long)newCycles,minGain,maxGain,oldPeak,newPeak,(unsigned long long)differences,maxDifferences);total+=cases;
 }
 std::printf("],\"cases\":%llu,\"independent_value_and_flags_oracles\":%llu}\n",(unsigned long long)total,(unsigned long long)total);
}
