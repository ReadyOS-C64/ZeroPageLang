#include "zeropage_peddle.cpp"
#include <array>
#include <cstdio>
#include <fstream>
#include <iterator>
#include <vector>
struct Span{unsigned a,b,size;};
class Kernel:public ZeroPagePeddleMachine{
public:
 unsigned origin=0,end=0,entry=0,top=0,exit=0,seedCell=0,countCell=0,stateCell=0,indexCell=0,ip=0,op=0,isp=0,pushes=0,initialSp=0,factor=0,bias=0;bool after=false,valid=true;unsigned visits=0,iteration=0,actualState=0;uint64_t initialCpu=0,exitCpu=0;bool exited=false;
 struct Access{unsigned address=0;bool present=false,reads=false,writes=false;};std::array<Access,65536>access{};bool auditing=false;uint64_t dataReads=0,dataWrites=0;
 std::vector<uint8_t>image;struct Ret{unsigned pc,sp;};std::vector<Ret>returns;uint64_t calls=0,spills=0;
 bool load(const char*path){std::ifstream f(path,std::ios::binary);std::vector<uint8_t>v{std::istreambuf_iterator<char>(f),{}};if(v.size()<3)return false;origin=v[0]|unsigned(v[1])<<8;image.assign(v.begin()+2,v.end());end=origin+image.size();return origin>=0x200&&end<0x8000;}
 unsigned word(unsigned a)const{return memory[a]|unsigned(memory[a+1])<<8;}
 uint64_t cpu()const{return unsigned(reg.a)|(uint64_t(reg.x)<<8)|(uint64_t(reg.y)<<16)|(uint64_t(getP())<<24)|(uint64_t(reg.sp)<<32);}
 bool run(unsigned seed,unsigned count,unsigned flags,unsigned sp){
  for(unsigned a=0;a<65536;++a)memory[a]=(a*29)^(a>>8)^0x73;
  auditing=false;std::memcpy(memory+origin,image.data(),image.size());resetCpu();clock=0;setPc(entry);reg.a=seed^0x56;reg.x=(seed>>8)^0x9b;reg.y=(seed*37+count*57)^0xa7;setP(flags);reg.sp=sp;initialSp=sp;memory[0]=0x2f;memory[1]=0x37;memory[0x100+sp+1]=255;memory[0x100+sp+2]=0xcd;memory[seedCell]=seed;memory[seedCell+1]=seed>>8;memory[countCell]=count;returns.clear();valid=true;visits=iteration=0;actualState=seed;exited=false;calls=spills=dataReads=dataWrites=0;
  for(unsigned steps=0;steps<1000000&&reg.pc!=0xce00&&valid;++steps){
   if(reg.pc<origin||reg.pc>=end)return false;
   if(reg.pc==top){
    if(!visits)initialCpu=cpu();
    else{if(after)return false;actualState=(2*actualState+factor*(iteration++)+bias)&65535;}
    if(word(stateCell)!=actualState||word(indexCell)!=iteration||memory[countCell]!=count){std::fprintf(stderr,"original iteration/state mismatch seed=%u count=%u j=%u\n",seed,count,iteration);return false;}++visits;
   }
   if(reg.pc==exit){if(exited)return false;exited=true;exitCpu=cpu();if(word(indexCell)!=count||memory[countCell]!=count)return false;}
   ip=reg.pc;op=memory[ip];isp=reg.sp;pushes=0;
   if(op==0x20){unsigned target=word(ip+1);if(target<origin||target>=end)return false;returns.push_back({ip+2,isp});++calls;}
   if(op==0x60){unsigned expected=returns.empty()?0xcdff:returns.back().pc;if(word(0x100+((isp+1)&255))!=expected)return false;}
   if(op==0x00)return false;
   unsigned popped=memory[0x100+((isp+1)&255)];auditing=true;stepInstruction();auditing=false;
   if(op==0x48&&(pushes!=1||reg.sp!=((isp-1)&255)))return false;
   if(op==0x68&&(reg.a!=popped||reg.sp!=((isp+1)&255)))return false;
   if(op==0x20&&(pushes!=2||reg.sp!=((isp-2)&255)))return false;
   if(op==0x60){unsigned expected=returns.empty()?0xce00:returns.back().pc+1;if(reg.pc!=expected||reg.sp!=((isp+2)&255))return false;if(!returns.empty())returns.pop_back();}
  }
  return valid&&exited&&returns.empty()&&reg.pc==0xce00&&reg.sp==sp+2&&visits==(after?1:count+1);
 }
protected:
 peddle::u8 read(peddle::u16 a)override{
  if(auditing){
   const auto&rule=access[ip];
   if(a>=ip&&a<=ip+2){} // Opcode/operand and documented idle fetches.
   else if((op&31)==16&&a==(((ip+2)&0xff00)|((ip+2+int8_t(memory[ip+1]))&255))){} // NMOS taken branch page-cross dummy read.
   else if(op==0x60&&a==word(0x100+isp+1)){} // RTS pre-increment return prefetch, address checked before stepping.
   else if(rule.present&&rule.reads&&a==rule.address)++dataReads;
   else if((op==0x20||op==0x60||op==0x48||op==0x68)&&a>=0x100+isp&&a<=0x100+isp+2&&a<=0x100+initialSp+2){}
   else{std::fprintf(stderr,"unexpected actual read pc=%04x op=%02x address=%04x\n",ip,op,a);valid=false;}
  }
  return ZeroPagePeddleMachine::read(a);
 }
 void write(peddle::u16 a,peddle::u8 v)override{
  if(a>=0x100&&a<0x200){
   if(op==0x20){unsigned ret=ip+2,expected=pushes?ret&255:ret>>8;if(pushes>=2||a!=0x100+((isp-pushes)&255)||v!=expected)valid=false;++pushes;}
   else if(op==0x48){if(a!=0x100+isp||v!=reg.a)valid=false;++spills;++pushes;}
   else valid=false;
  }
  else if(auditing){const auto&rule=access[ip];if(!rule.present||!rule.writes||a!=rule.address){std::fprintf(stderr,"unexpected actual write pc=%04x address=%04x\n",ip,a);valid=false;}++dataWrites;}
  ZeroPagePeddleMachine::write(a,v);
 }
};
unsigned oracle(unsigned seed,unsigned count,unsigned a,unsigned b){for(unsigned i=0;i<count;++i)seed=(2*seed+a*i+b)&65535;return seed;}
int main(int argc,char**argv){if(argc!=4)return 2;Kernel a,b;b.after=true;if(!a.load(argv[1])||!b.load(argv[2]))return 3;std::ifstream in(argv[3]);unsigned factor,bias,n;in>>factor>>bias;a.factor=b.factor=factor;a.bias=b.bias=bias;
 for(auto*m:{&a,&b})in>>m->entry>>m->top>>m->exit>>m->seedCell>>m->countCell>>m->stateCell>>m->indexCell;
 in>>n;std::vector<Span>spans(n);for(auto&s:spans)in>>s.a>>s.b>>s.size;for(auto*m:{&a,&b}){unsigned size;in>>size;for(unsigned j=0;j<size;++j){unsigned pc,address,reads,writes;in>>pc>>address>>reads>>writes;if(pc>=65536||address>=65536)return 4;m->access[pc]={address,true,bool(reads),bool(writes)};}}if(!in)return 4;
 uint64_t pairs=0,cyclesA=0,cyclesB=0,callsA=0,callsB=0,spillsA=0,spillsB=0;
 auto run=[&](unsigned seed,unsigned count){constexpr unsigned contexts[]={16,127,241,249};unsigned sp=contexts[pairs&3],p=0x20|((seed^count)&0xc7);unsigned expected=oracle(seed,count,factor,bias);
  if(!a.run(seed,count,p,sp)||!b.run(seed,count,p,sp)){std::fprintf(stderr,"execute failure seed=%u count=%u valid=%u/%u\n",seed,count,a.valid,b.valid);return false;}
  unsigned av=a.reg.a|unsigned(a.reg.x)<<8,bv=b.reg.a|unsigned(b.reg.x)<<8;
  if(a.cpu()!=b.cpu()||a.initialCpu!=b.initialCpu||a.exitCpu!=b.exitCpu||av!=expected||bv!=expected||a.word(a.stateCell)!=expected||b.word(b.stateCell)!=expected){std::fprintf(stderr,"ABI/source mismatch seed=%u count=%u result=%u/%u expected=%u rawCPU=%u entry=%u exit=%u\n",seed,count,av,bv,expected,a.cpu()==b.cpu(),a.initialCpu==b.initialCpu,a.exitCpu==b.exitCpu);return false;}
  for(auto s:spans)if(std::memcmp(a.memory+s.a,b.memory+s.b,s.size)){std::fprintf(stderr,"retained object mismatch seed=%u count=%u old=%04x new=%04x size=%u\n",seed,count,s.a,s.b,s.size);return false;}
  for(unsigned addr=0;addr<65536;++addr){if((addr>=a.origin&&addr<a.end)||(addr>=b.origin&&addr<b.end)||(addr>=0x100&&addr<=0x100+sp))continue;if(a.memory[addr]!=b.memory[addr]){std::fprintf(stderr,"external/live stack mismatch seed=%u count=%u addr=%04x\n",seed,count,addr);return false;}}
  cyclesA+=a.clock;cyclesB+=b.clock;callsA+=a.calls;callsB+=b.calls;spillsA+=a.spills;spillsB+=b.spills;++pairs;return true;
 };
 for(unsigned seed=0;seed<65536;++seed)if(!run(seed,1))return 5;
 constexpr unsigned edges[]={0,1,127,128,255,256,257,32767,32768,33023,33024,33025,65279,65280,65534,65535};for(auto seed:edges)for(unsigned count=0;count<256;++count)if(!run(seed,count))return 5;
 std::printf("{\"status\":\"green\",\"pairs\":%llu,\"cycles\":[%llu,%llu],\"actual_private_calls\":[%llu,%llu],\"actual_spills\":[%llu,%llu]}\n",(unsigned long long)pairs,(unsigned long long)cyclesA,(unsigned long long)cyclesB,(unsigned long long)callsA,(unsigned long long)callsB,(unsigned long long)spillsA,(unsigned long long)spillsB);
}
