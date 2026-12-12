#include "zeropage_peddle.cpp"
#include <array>
#include <cstdio>
#include <fstream>
#include <iterator>
struct Event { unsigned address,value;bool write;bool operator==(const Event&)const=default; };
class Probe:public ZeroPagePeddleMachine {
public:
 std::vector<unsigned char> image;std::array<unsigned char,65536> seeded{};std::vector<Event> bus;unsigned peak=0;
 bool load(const char*path){std::ifstream f(path,std::ios::binary);std::vector<unsigned char> p((std::istreambuf_iterator<char>(f)),{});if(p.size()<3||p[0]!=0||p[1]!=0x20)return false;image.assign(p.begin()+2,p.end());for(unsigned i=0;i<65536;++i)seeded[i]=(i*29)^(i>>8)^0x73;seeded[0]=0x2f;seeded[1]=0x37;return true;}
 bool run(unsigned seed,unsigned decimal){std::memcpy(memory,seeded.data(),65536);std::memcpy(memory+0x2000,image.data(),image.size());for(unsigned i=0;i<5;++i)memory[0x2000+i]=(seed>>((i&1)*8))^(i*71);resetCpu();clock=0;setPc(0x2005);constexpr unsigned contexts[]={8,127,241,249};unsigned sp=contexts[seed&3];reg.sp=sp;reg.a=seed;reg.x=seed>>8;reg.y=(seed*17)^(seed>>8);setP(0x20|decimal|(seed&0xc7));memory[0x100+sp+1]=0xff;memory[0x100+sp+2]=0xcd;bus.clear();peak=0;
  for(unsigned count=0;count<400&&reg.pc!=0xce00;++count){if(reg.pc<0x2005||reg.pc>=0x3000)return false;stepInstruction();if(reg.sp<sp)peak=std::max(peak,sp-unsigned(reg.sp));}if(reg.pc!=0xce00||reg.sp!=sp+2)return false;for(unsigned i=sp+1;i<256;++i)if(memory[0x100+i]!=(i==sp+1?0xff:i==sp+2?0xcd:seeded[0x100+i]))return false;return true;
 }
protected:
 bool observed(unsigned a){return(a>=0xd000&&a<0xe000)||(a>=0xc100&&a<0xc120);}
 peddle::u8 read(peddle::u16 a)override{auto v=ZeroPagePeddleMachine::read(a);if(observed(a))bus.push_back({a,v,false});return v;}
 void write(peddle::u16 a,peddle::u8 v)override{if(observed(a))bus.push_back({a,v,true});ZeroPagePeddleMachine::write(a,v);}
};
int main(int argc,char**argv){if(argc!=4)return 2;Probe old,now;if(!old.load(argv[1])||!now.load(argv[2]))return 3;unsigned end=std::stoul(argv[3]);uint64_t pairs=0,decimal=0,oldCycles=0,newCycles=0;for(unsigned seed=0;seed<65536;++seed)for(unsigned d:{0,8}){
 if(!old.run(seed,d)||!now.run(seed,d)||old.reg.a!=now.reg.a||old.reg.x!=now.reg.x||old.reg.y!=now.reg.y||old.getP()!=now.getP()||old.reg.sp!=now.reg.sp||old.peak!=now.peak||old.bus!=now.bus||std::memcmp(old.memory,now.memory,256)||std::memcmp(old.memory+0x200,now.memory+0x200,0x2005-0x200)||std::memcmp(old.memory+end,now.memory+end,65536-end)){std::fprintf(stderr,"mismatch seed=%u D=%u\n",seed,d);return 4;}
 ++pairs;if(d)++decimal;oldCycles+=old.clock;newCycles+=now.clock;
 }std::printf("{\"pairs\":%llu,\"decimal_pairs\":%llu,\"cycles\":[%llu,%llu]}\n",(unsigned long long)pairs,(unsigned long long)decimal,(unsigned long long)oldCycles,(unsigned long long)newCycles);}
