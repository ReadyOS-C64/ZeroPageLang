#include "zeropage_peddle.cpp"
#include <array>
#include <cstdio>
#include <fstream>
#include <iterator>
#include <string>
#include <vector>
struct Pub { unsigned byte,value;bool operator==(const Pub&)const=default; };
struct Marker {unsigned pc,byte,reg;};
struct Event {unsigned address,value;bool write;bool operator==(const Event&)const=default;};
class Machine:public ZeroPagePeddleMachine { public:
 std::vector<uint8_t>image;unsigned origin=0,entry=0,formal=0,width=0,op=0;bool now=false,capture=false,valid=true;
 std::vector<Marker>markers;std::vector<Pub>pubs;std::vector<Event>hardware;
 bool load(const char*path){std::ifstream f(path,std::ios::binary);std::vector<uint8_t>p{std::istreambuf_iterator<char>(f),{}};if(p.size()<3)return false;origin=p[0]|unsigned(p[1])<<8;image.assign(p.begin()+2,p.end());return origin>=0x200&&origin+image.size()<0xa000;}
 unsigned value(unsigned r)const{return r==0?reg.a:r==1?reg.x:reg.y;}
 uint8_t read(peddle::u16 a)override{auto v=ZeroPagePeddleMachine::read(a);if(capture&&a>=0x100&&a<0x200)hardware.push_back({a,v,false});return v;}
 void write(peddle::u16 a,peddle::u8 v)override{
  if(capture){
   if(a>=0x100&&a<0x200)hardware.push_back({a,v,true});
   if(!now&&a>=formal&&a<formal+width){unsigned b=a-formal;if(op!=(b?0x8e:0x8d))valid=false;pubs.push_back({b,v});}
   else valid=false; // No other ordinary/device/code writes are hidden.
  }
  ZeroPagePeddleMachine::write(a,v);
 }
 bool run(unsigned payload,unsigned flags,unsigned index,const std::array<uint8_t,65536>&seed){
  capture=false;std::memcpy(memory,seed.data(),65536);std::memcpy(memory+origin,image.data(),image.size());resetCpu();clock=0;setPc(entry);
  constexpr unsigned contexts[]={16,127,241,249};reg.a=payload&255;reg.x=payload>>8;reg.y=(payload^(flags*11))&255;reg.sp=contexts[index&3];setP(flags);memory[0x100+reg.sp+1]=255;memory[0x100+reg.sp+2]=0xcd;pubs.clear();hardware.clear();valid=true;
  for(unsigned steps=0;steps<100&&reg.pc!=0xce00&&valid;++steps){
   if(reg.pc<origin||reg.pc>=origin+image.size())return false;
   if(now)for(auto m:markers)if(reg.pc==m.pc)pubs.push_back({m.byte,value(m.reg)});
   op=memory[reg.pc];capture=true;stepInstruction();capture=false;
  }
  return valid&&reg.pc==0xce00;
 }
};
int main(int argc,char**argv){
 if(argc<4)return 2;Machine old,now;if(!old.load(argv[1])||!now.load(argv[2]))return 3;now.now=true;
 std::ifstream plan(argv[3]);unsigned n;if(!(plan>>old.entry>>now.entry>>old.formal>>old.width>>n)||old.width<1||old.width>2)return 4;
 for(unsigned i=0;i<n;++i){Marker m;if(!(plan>>m.pc>>m.byte>>m.reg)||m.byte>=old.width||m.reg>2)return 4;now.markers.push_back(m);}if(argc>4)now.markers.back().reg=2;
 std::array<uint8_t,65536>seed;for(unsigned a=0;a<seed.size();++a)seed[a]=(a*37+(a>>7)+0x53)&255;
 unsigned cases=0;uint64_t cyclesOld=0,cyclesNew=0,publications=0;
 for(unsigned a=0;a<256;++a)for(unsigned p=0;p<256;++p){unsigned payload=a|(((a*37+p*73)^129)&255)<<8;
  if(!old.run(payload,p,cases,seed)||!now.run(payload,p,cases,seed))return 5;
  if(old.reg.a!=now.reg.a||old.reg.x!=now.reg.x||old.reg.y!=now.reg.y||old.reg.sp!=now.reg.sp||old.getP()!=now.getP()||old.hardware!=now.hardware||old.pubs!=now.pubs||old.pubs.size()!=old.width||old.clock-now.clock!=4*old.width){std::fprintf(stderr,"mismatch payload=%u P=%u rawCPU=%u publications=%u\n",payload,p,unsigned(old.reg.a==now.reg.a&&old.reg.x==now.reg.x&&old.reg.y==now.reg.y&&old.reg.sp==now.reg.sp&&old.getP()==now.getP()),unsigned(old.pubs==now.pubs));return 6;}
  for(unsigned b=0;b<old.width;++b)if(old.memory[old.formal+b]!=old.pubs[b].value||old.pubs[b].byte!=b)return 7;
  ++cases;publications+=old.pubs.size();cyclesOld+=old.clock;cyclesNew+=now.clock;
 }
 std::printf("{\"status\":\"green\",\"cases\":%u,\"actual_publication_byte_checks\":%llu,\"cycles\":[%llu,%llu],\"supplied_status_bytes\":256,\"rotating_SP_contexts\":4}\n",cases,(unsigned long long)publications,(unsigned long long)cyclesOld,(unsigned long long)cyclesNew);
}
