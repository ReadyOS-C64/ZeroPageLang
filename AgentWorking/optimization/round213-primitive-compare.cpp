#include "zeropage_peddle.cpp"
#include <array>
#include <cstdio>
#include <fstream>
#include <iterator>
#include <map>
#include <tuple>
using Event=std::tuple<unsigned,unsigned,unsigned>;
struct Rule{unsigned address;bool reads,writes;};
class Kernel:public ZeroPagePeddleMachine{
public:
 unsigned origin=0,end=0,entry=0,ip=0,op=0,isp=0,initialSp=0,pushPc=0,popPc=0,savedA=0,savedSp=0,pushes=0,pops=0;
 bool valid=true,auditing=false,dropScratch=false,active=false;
 std::vector<uint8_t>image;std::map<unsigned,Rule>rules;std::vector<Event>events;
 bool load(const char*path){std::ifstream f(path,std::ios::binary);std::vector<uint8_t>v{std::istreambuf_iterator<char>(f),{}};if(v.size()<3)return false;origin=v[0]|unsigned(v[1])<<8;image.assign(v.begin()+2,v.end());end=origin+image.size();for(unsigned a=0;a<65536;++a)memory[a]=(a*29)^(a>>8)^0x73;std::memcpy(memory+origin,image.data(),image.size());return origin>=0x200&&end<0x8000;}
 unsigned word(unsigned a)const{return memory[a]|unsigned(memory[a+1])<<8;}
 uint64_t cpu()const{return unsigned(reg.a)|(uint64_t(reg.x)<<8)|(uint64_t(reg.y)<<16)|(uint64_t(getP())<<24)|(uint64_t(reg.sp)<<32);}
 bool run(unsigned low,unsigned x,unsigned p,unsigned sp){
  auditing=false;resetCpu();clock=0;setPc(entry);reg.a=(low*73+x*29)^0x56;reg.x=x;reg.y=(low*17+p)^0xa7;setP(p);reg.sp=sp;initialSp=sp;
  for(unsigned a=0x100;a<0x200;++a)memory[a]=(a*29)^(a>>8)^0x73;
  for(unsigned a=0xc800;a<0xc840;++a)memory[a]=(a*29)^(a>>8)^0x73;
  for(unsigned a=0xf7;a<0xfb;++a)memory[a]=0xa5;
  memory[0xc8ff]=0xa5;memory[0xc802]=low;memory[0x100+sp+1]=255;memory[0x100+sp+2]=0xcd;
  events.clear();valid=true;active=false;pushes=pops=0;
  for(unsigned steps=0;steps<150&&reg.pc!=0xce00&&valid;++steps){
   ip=reg.pc;if(ip<origin||ip>=end)return false;op=memory[ip];isp=reg.sp;
   if(op==0x48){if(ip!=pushPc||active)return false;savedA=reg.a;savedSp=isp;active=true;}
   if(op==0x68){if(ip!=popPc||!active||isp!=((savedSp-1)&255)||memory[0x100+savedSp]!=savedA)return false;}
   if(op==0x60&&(active||word(0x100+isp+1)!=0xcdff))return false;
   if(op==0x00||op==0x20)return false;
   auditing=true;stepInstruction();auditing=false;
   if(op==0x48&&(pushes!=1||reg.sp!=((isp-1)&255)))return false;
   if(op==0x68){if(reg.a!=savedA||reg.sp!=savedSp)return false;active=false;++pops;}
  }
  return valid&&reg.pc==0xce00&&reg.sp==sp+2&&!active&&pushes==(pushPc?1:0)&&pops==pushes;
 }
protected:
 peddle::u8 read(peddle::u16 a)override{
  auto value=ZeroPagePeddleMachine::read(a);if(!auditing)return value;
  const auto rule=rules.find(ip);
  if(rule!=rules.end()&&rule->second.reads&&a==rule->second.address){events.emplace_back(0,a,value);return value;}
  if(a>=ip&&a<=ip+2)return value;
  if((op&31)==16&&a==(((ip+2)&0xff00)|((ip+2+int8_t(memory[ip+1]))&255)))return value;
  if(op==0x60&&a==0xcdff)return value; // Actual validated pre-increment return prefetch.
  if(a>=0x100&&a<0x200){
   if(op==0x68&&ip==popPc&&active&&a>=0x100+isp&&a<=0x100+isp+1)return value;
   if(op==0x60&&a>=0x100+isp&&a<=0x100+isp+2){
    // NMOS IDLE_PULL reads the freed current-SP byte before the two live
    // return bytes. Only the independently certified removed spill can differ.
    events.emplace_back(2,a,dropScratch&&a==0x100+initialSp?0x100:value);return value;
   }
  }
  std::fprintf(stderr,"unexpected read pc=%04x op=%02x address=%04x\n",ip,op,a);valid=false;return value;
 }
 void write(peddle::u16 a,peddle::u8 v)override{
  if(a>=0x100&&a<0x200){
   if(op!=0x48||ip!=pushPc||!active||a!=0x100+savedSp||v!=savedA)valid=false;else++pushes;
  }else{
   const auto rule=rules.find(ip);if(rule==rules.end()||!rule->second.writes||rule->second.address!=a)valid=false;
   events.emplace_back(1,a,v);
  }
  ZeroPagePeddleMachine::write(a,v);
 }
};
int main(int argc,char**argv){
 if(argc!=4)return 2;Kernel a,b;if(!a.load(argv[1])||!b.load(argv[2]))return 3;
 std::ifstream in(argv[3]);unsigned dropped=0;in>>a.entry>>b.entry>>a.pushPc>>a.popPc>>dropped;a.dropScratch=b.dropScratch=dropped;
 for(auto*m:{&a,&b}){unsigned size;in>>size;for(unsigned j=0;j<size;++j){unsigned pc,address,r,w;in>>pc>>address>>r>>w;m->rules[pc]={address,bool(r),bool(w)};}}if(!in)return 4;
 uint64_t pairs=0,cyclesA=0,cyclesB=0,events=0;
 auto run=[&](unsigned low,unsigned x,unsigned p){constexpr unsigned contexts[]={16,127,241,249};unsigned sp=contexts[pairs&3];if(!a.run(low,x,p,sp)||!b.run(low,x,p,sp)){std::fprintf(stderr,"execute failure low=%u x=%u p=%u valid=%u/%u\n",low,x,p,a.valid,b.valid);return false;}
  if(a.cpu()!=b.cpu()||a.events!=b.events||a.clock<b.clock){std::fprintf(stderr,"raw/events/cost mismatch low=%u x=%u p=%u raw=%u events=%u costs=%llu/%llu\n",low,x,p,a.cpu()==b.cpu(),a.events==b.events,(unsigned long long)a.clock,(unsigned long long)b.clock);return false;}
  for(unsigned addr=0x100;addr<0x200;++addr)if(!(dropped&&addr==0x100+sp)&&a.memory[addr]!=b.memory[addr])return false;
  for(unsigned addr=0xf7;addr<0xfb;++addr)if(a.memory[addr]!=b.memory[addr])return false;
  for(unsigned addr=0xc800;addr<0xc840;++addr)if(a.memory[addr]!=b.memory[addr])return false;
  if(a.memory[0xc8ff]!=b.memory[0xc8ff])return false;
  ++pairs;cyclesA+=a.clock;cyclesB+=b.clock;events+=a.events.size();return true;
 };
 for(unsigned low=0;low<256;++low)for(unsigned x=0;x<256;++x)for(unsigned bits=0;bits<16;++bits){unsigned p=0x20|(bits&1)|((bits&2)<<1)|((bits&4)<<1)|((bits&8)<<3)|((low^x)&0x92);if(!run(low,x,p))return 5;}
 for(unsigned low=0;low<256;++low)for(unsigned p=0;p<256;++p)if(!run(low,(p*73)^low,p))return 5;
 std::printf("{\"status\":\"green\",\"pairs\":%llu,\"cycles\":[%llu,%llu],\"ordered_events\":%llu}\n",(unsigned long long)pairs,(unsigned long long)cyclesA,(unsigned long long)cyclesB,(unsigned long long)events);
}
