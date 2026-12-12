#include "zeropage_peddle.cpp"
#include <array>
#include <cstdio>
#include <fstream>
#include <iterator>
#include <algorithm>
struct Span {unsigned oldAddress,newAddress,size;};
struct Slot {std::string name;unsigned kind,oldOffset,newOffset,oldSize,newSize;};
struct Frame {std::string name;unsigned oldEntry,newEntry,oldSize,newSize,width;std::vector<Slot>slots;};
struct Event {unsigned address,value;bool write;bool operator==(const Event&)const=default;};
struct Role {unsigned tag,activation,slot,byte,value;bool operator==(const Role&)const=default;};
struct Active {unsigned fi,base,size,hardwareSp,id;std::array<bool,256> initialized{};};
class Probe:public ZeroPagePeddleMachine {
public:
 unsigned origin=0,end=0,peak=0,softwarePeak=0,initialSp=0,arenaBase=0,arenaSize=0;bool current=false,valid=true;
 std::vector<uint8_t> image;std::array<uint8_t,65536> seeded{};
 std::array<bool,256> covered{},written{};std::vector<Event>bus;std::vector<unsigned>activations;std::vector<Role>roles;std::vector<Active>active;const std::vector<Frame>*frames=nullptr;
 bool load(const char*path){std::ifstream f(path,std::ios::binary);std::vector<uint8_t>p((std::istreambuf_iterator<char>(f)),{});if(p.size()<3)return false;origin=p[0]|unsigned(p[1])<<8;end=origin+p.size()-2;if(end>=0xc000)return false;image.assign(p.begin()+2,p.end());for(unsigned i=0;i<65536;++i)seeded[i]=(i*29)^(i>>8)^0x73;seeded[0]=0x2f;seeded[1]=0x37;return true;}
 unsigned offset(const Slot&s)const{return current?s.newOffset:s.oldOffset;}
 unsigned size(const Slot&s)const{return current?s.newSize:s.oldSize;}
 void enter(unsigned fi,unsigned fp,unsigned sp){
  const auto&f=(*frames)[fi];unsigned bytes=current?f.newSize:f.oldSize;
  if(fp<initialSp||fp+bytes>arenaBase+arenaSize||sp!=fp+bytes){valid=false;return;}
  if(active.empty()){if(fp!=initialSp){valid=false;return;}}
  else {const auto&p=active.back();if(fp!=p.base+p.size+2||(memory[fp-2]|unsigned(memory[fp-1])<<8)!=p.base){valid=false;return;}covered[fp-2-arenaBase]=covered[fp-1-arenaBase]=true;}
  unsigned id=activations.size();activations.push_back(fi);Active a{fi,fp,bytes,unsigned(reg.sp),id};
  roles.push_back({4,id,0,0,unsigned(reg.a)|(unsigned(reg.x)<<8)|(unsigned(reg.y)<<16)|(unsigned(getP())<<24)});
  roles.push_back({5,id,0,0,unsigned(reg.sp)});
  for(unsigned off=0;off<bytes;++off)covered[fp+off-arenaBase]=true;
  for(unsigned si=0;si<f.slots.size();++si){auto&s=f.slots[si];if(s.kind!=1)continue;for(unsigned b=0;b<size(s);++b){a.initialized[offset(s)+b]=true;roles.push_back({0,id,si,b,memory[fp+offset(s)+b]});}}
  softwarePeak=std::max(softwarePeak,fp+bytes-arenaBase);active.push_back(a);
 }
 void leave(){
  auto a=active.back();auto&f=(*frames)[a.fi];
  roles.push_back({6,a.id,0,0,unsigned(reg.a)|(unsigned(reg.x)<<8)|(unsigned(reg.y)<<16)|(unsigned(getP())<<24)});
  roles.push_back({7,a.id,0,0,unsigned(reg.sp)});
  for(unsigned si=0;si<f.slots.size();++si){auto&s=f.slots[si];if(!s.kind)continue;for(unsigned b=0;b<size(s);++b)if(a.initialized[offset(s)+b])roles.push_back({2,a.id,si,b,memory[a.base+offset(s)+b]});}
  if(f.width)roles.push_back({3,a.id,0,0,unsigned(reg.a)|(f.width==2?unsigned(reg.x)<<8:0)});
  active.pop_back();
 }
 bool run(unsigned entry,unsigned parameter,unsigned seed,unsigned count,unsigned workload,unsigned index,const std::vector<Span>&spans,const std::vector<Frame>&fs,bool now,unsigned softSp,unsigned softFp,unsigned base,unsigned capacity,unsigned prefix){
  current=now;frames=&fs;std::memcpy(memory,seeded.data(),65536);std::memcpy(memory+origin,image.data(),image.size());for(auto s:spans)std::memset(memory+(current?s.newAddress:s.oldAddress),0xa5,s.size);
  covered.fill(false);written.fill(false);bus.clear();roles.clear();active.clear();activations.clear();valid=true;resetCpu();clock=0;setPc(entry);constexpr unsigned contexts[]={16,127,241,249};unsigned sp=contexts[index&3];reg.sp=sp;reg.a=seed^0x56;reg.x=(seed>>8)^0x9b;reg.y=(count*57)^0xa7;setP(0x20|((seed^count)&0xc7));memory[0x100+sp+1]=0xff;memory[0x100+sp+2]=0xcd;
  arenaBase=base;arenaSize=capacity;initialSp=base+prefix;if(softSp){memory[softSp]=initialSp;memory[softSp+1]=initialSp>>8;memory[softFp]=initialSp;memory[softFp+1]=initialSp>>8;}
  if(parameter){memory[parameter]=seed;if(workload!=13&&workload!=14)memory[parameter+1]=seed>>8;}else{memory[0xc100]=seed;memory[0xc101]=seed>>8;memory[0xc102]=workload?count:(seed^(seed>>8)^count)&255;if(!workload)memory[0xc103]=count;memory[0xc110]=0x5a;memory[0xc111]=0xa5;}
  peak=0;softwarePeak=prefix;
  for(unsigned i=0;i<200000&&reg.pc!=0xce00&&valid;++i){if(reg.pc<origin||reg.pc>=end)return false;
   for(unsigned fi=0;fi<fs.size();++fi)if(reg.pc==(current?fs[fi].newEntry:fs[fi].oldEntry)){enter(fi,memory[softFp]|unsigned(memory[softFp+1])<<8,memory[softSp]|unsigned(memory[softSp+1])<<8);break;}
   if(!valid)return false;
   if(memory[reg.pc]==0x60&&!active.empty()&&reg.sp==active.back().hardwareSp)leave();
   stepInstruction();if(reg.sp<sp)peak=std::max(peak,sp-unsigned(reg.sp));
  }
  if(!valid||reg.pc!=0xce00||reg.sp!=sp+2||!active.empty())return false;
  if(softSp&&((memory[softSp]|unsigned(memory[softSp+1])<<8)!=initialSp||(memory[softFp]|unsigned(memory[softFp+1])<<8)!=initialSp))return false;
  for(unsigned a=sp+1;a<256;++a)if(memory[0x100+a]!=(a==sp+1?0xff:a==sp+2?0xcd:seeded[0x100+a]))return false;
  if(softSp)for(unsigned a=base;a<initialSp;++a)if(memory[a]!=seeded[a])return false;
  for(unsigned off=0;off<capacity;++off)if(written[off]&&!covered[off])return false;
  return true;
 }
 bool sameRam(const Probe&o,const std::vector<Span>&spans,unsigned&exceptions)const{
  unsigned top=std::max(end,o.end);if(origin!=o.origin||std::memcmp(memory,o.memory,256)||std::memcmp(memory+0x200,o.memory+0x200,origin-0x200)||activations!=o.activations||roles!=o.roles)return false;
  for(auto s:spans)if(std::memcmp(memory+s.oldAddress,o.memory+s.newAddress,s.size))return false;
  if(!arenaSize)return !std::memcmp(memory+top,o.memory+top,65536-top);
  if(top>arenaBase||arenaBase!=o.arenaBase||arenaSize!=o.arenaSize||std::memcmp(memory+top,o.memory+top,arenaBase-top)||std::memcmp(memory+arenaBase+arenaSize,o.memory+arenaBase+arenaSize,65536-arenaBase-arenaSize))return false;
  for(unsigned off=0;off<arenaSize;++off)if(memory[arenaBase+off]!=o.memory[arenaBase+off]){if(arenaBase+off<initialSp||arenaBase+off<o.initialSp||!(written[off]||o.written[off])||!(covered[off]||o.covered[off]))return false;++exceptions;}
  return true;
 }
protected:
 peddle::u8 read(peddle::u16 a)override{auto v=ZeroPagePeddleMachine::read(a);if(a>=0xc100&&a<0xc120)bus.push_back({a,v,false});return v;}
 void write(peddle::u16 address,peddle::u8 v)override{
  if(address>=0xc100&&address<0xc120)bus.push_back({address,v,true});
  if(address>=arenaBase&&address<arenaBase+arenaSize){written[address-arenaBase]=true;if(address<initialSp)valid=false;
   for(auto it=active.rbegin();it!=active.rend();++it){auto&a=*it;if(address<a.base||address>=a.base+a.size)continue;auto&f=(*frames)[a.fi];for(unsigned si=0;si<f.slots.size();++si){auto&s=f.slots[si];if(s.kind&&address>=a.base+offset(s)&&address<a.base+offset(s)+size(s)){unsigned b=address-a.base-offset(s);roles.push_back({1,a.id,si,b,v});a.initialized[offset(s)+b]=true;break;}}break;}
  }
  ZeroPagePeddleMachine::write(address,v);
 }
};
unsigned oracle(unsigned mode,unsigned seed,unsigned count,unsigned literal){if(mode>=10)return mode==11?(seed-literal)&65535:mode==12?(literal-seed)&65535:mode==13?((seed&255)+literal)&255:mode==14?((seed&255)+literal)&65535:(seed+literal)&65535;uint64_t value=seed;if(mode==0){unsigned sample=(seed^(seed>>8)^count)&255;for(unsigned i=0;i<count;++i){unsigned n=(sample+9*i)&255;value+=n<64?3:n<160?256:512;}}else if(mode==1){value+=uint64_t(count)*0x8103+uint64_t(count)*(count-1)/2;}else{value=count<16?uint64_t(seed)<<count:0;for(unsigned i=0;i<count;++i){unsigned e=count-1-i;if(e<16)value+=uint64_t(9*i+0x305)<<e;}}return value&65535;}
int main(int argc,char**argv){if(argc!=4)return 2;Probe old,now;if(!old.load(argv[1])||!now.load(argv[2]))return 3;unsigned oe,ne,op,np,mode,literal,os,of,ns,nf,base,capacity,prefix,spanCount,frameCount;std::ifstream in(argv[3]);if(!(in>>oe>>ne>>op>>np>>mode>>literal>>os>>of>>ns>>nf>>base>>capacity>>prefix>>spanCount>>frameCount))return 4;if(capacity>256||prefix>capacity)return 4;std::vector<Span>spans(spanCount);for(auto&s:spans)if(!(in>>s.oldAddress>>s.newAddress>>s.size))return 4;std::vector<Frame>frames(frameCount);for(auto&f:frames){unsigned slotCount;if(!(in>>f.name>>f.oldEntry>>f.newEntry>>f.oldSize>>f.newSize>>f.width>>slotCount))return 4;f.slots.resize(slotCount);for(auto&s:f.slots)if(!(in>>s.name>>s.kind>>s.oldOffset>>s.newOffset>>s.oldSize>>s.newSize))return 4;}uint64_t cases=0,oldCycles=0,newCycles=0,exceptions=0;unsigned peakOld=0,peakNow=0,softOld=0,softNow=0,maxExceptions=0;long long minGain=INT64_MAX,maxGain=INT64_MIN;
 auto check=[&](unsigned seed,unsigned count){unsigned differences=0;if(!old.run(oe,op,seed,count,mode,cases,spans,frames,false,os,of,base,capacity,prefix)||!now.run(ne,np,seed,count,mode,cases,spans,frames,true,ns,nf,base,capacity,prefix)){std::fprintf(stderr,"execution guard seed=%u count=%u\n",seed,count);return false;}unsigned result=op?now.reg.a|unsigned(now.reg.x)<<8:now.memory[0xc110]|unsigned(now.memory[0xc111])<<8,expected=oracle(mode,seed,count,literal);
 if(result!=expected||old.reg.a!=now.reg.a||old.reg.x!=now.reg.x||old.reg.y!=now.reg.y||old.reg.sp!=now.reg.sp||old.getP()!=now.getP()||old.bus!=now.bus||!old.sameRam(now,spans,differences)||now.peak>old.peak||now.softwarePeak>old.softwarePeak){std::fprintf(stderr,"mismatch seed=%u count=%u A=%u/%u X=%u/%u Y=%u/%u P=%u/%u result=%u expected=%u\n",seed,count,old.reg.a,now.reg.a,old.reg.x,now.reg.x,old.reg.y,now.reg.y,old.getP(),now.getP(),result,expected);return false;}++cases;oldCycles+=old.clock;newCycles+=now.clock;exceptions+=differences;maxExceptions=std::max(maxExceptions,differences);peakOld=std::max(peakOld,old.peak);peakNow=std::max(peakNow,now.peak);softOld=std::max(softOld,old.softwarePeak);softNow=std::max(softNow,now.softwarePeak);auto gain=static_cast<long long>(old.clock)-static_cast<long long>(now.clock);minGain=std::min(minGain,gain);maxGain=std::max(maxGain,gain);return true;};
 for(unsigned seed=0;seed<65536;++seed)if(!check(seed,1))return 5;
 if(!op){constexpr unsigned edges[]={0,1,2,127,128,254,255,256,257,511,0x7fff,0x8000,0x80ff,0xff00,0xfffe,0xffff};for(unsigned seed:edges)for(unsigned count=0;count<256;++count)if(!check(seed,count))return 6;}
 std::printf("{\"cases\":%llu,\"binary_oracles\":%llu,\"cycles\":[%llu,%llu],\"gain_range\":[%lld,%lld],\"peak\":[%u,%u],\"software_peak\":[%u,%u],\"dead_frame_byte_differences\":%llu,\"max_dead_frame_bytes\":%u}\n",(unsigned long long)cases,(unsigned long long)cases,(unsigned long long)oldCycles,(unsigned long long)newCycles,minGain,maxGain,peakOld,peakNow,softOld,softNow,(unsigned long long)exceptions,maxExceptions);}
