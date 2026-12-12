#include "zeropage_peddle.cpp"
#include <fstream>
#include <iterator>
#include <algorithm>
struct Access{unsigned address,value;bool write;bool operator==(const Access&)const=default;};
struct Probe:ZeroPagePeddleMachine {
 std::vector<uint8_t> image;std::vector<Access>bus;unsigned reads=0,writes=0;bool valid=true;
 void load(const char*p){std::ifstream f(p,std::ios::binary);std::vector<uint8_t>v((std::istreambuf_iterator<char>(f)),{});if(v.size()<3||v[0]!=0||v[1]!=0x20)std::abort();image.assign(v.begin()+2,v.end());std::memset(memory,0xa5,65536);}
 void run(unsigned seed,unsigned flags,unsigned y,unsigned base){std::memcpy(memory+base,image.data(),image.size());memory[0xc100]=(seed^(seed>>8))&255;memory[0xc101]=seed>>8;resetCpu();clock=0;setPc(base);reg.a=seed;reg.x=seed>>8;reg.y=y;constexpr unsigned contexts[]={16,127,241,249};unsigned sp=contexts[seed&3];reg.sp=sp;setP(flags);memory[0x100+sp+1]=0xff;memory[0x100+sp+2]=0xcd;reads=writes=0;bus.clear();valid=true;for(unsigned i=0;i<50&&reg.pc!=0xce00;++i)stepInstruction();if(reg.pc!=0xce00||reg.sp!=sp+2)std::abort();}
protected:
 peddle::u8 read(peddle::u16 a)override{if(a==0xc100)++reads;auto value=ZeroPagePeddleMachine::read(a);if((a>=0x100&&a<0x200)||a==0xc100||a==0xc101)bus.push_back({a,value,false});return value;}
 void write(peddle::u16 a,peddle::u8 v)override{++writes;if(a<0x100||a>=0x200)valid=false;bus.push_back({a,v,true});ZeroPagePeddleMachine::write(a,v);}
};
int main(int argc,char**argv){if(argc!=4)return 2;Probe a,b;a.load(argv[1]);b.load(argv[2]);unsigned mode=std::stoul(argv[3]);uint64_t cases=0,cyclesA=0,cyclesB=0;unsigned minGain=999,maxGain=0;for(unsigned base:{0x2000,0x20f6,0x20fb,0x20ff})for(unsigned seed=0;seed<65536;++seed)for(unsigned flags:{0,1,0x22,0x65,0x88,0x8b,0xcc,0xff})for(unsigned y:{0,127,128,255}){a.run(seed,flags,y,base);b.run(seed,flags,y,base);unsigned input=(seed^(seed>>8))&255,expected=mode==4?((input|unsigned(seed>>8)<<8)*2)&65535:input*(mode==1?4:2);if(a.reg.a!=b.reg.a||a.reg.x!=b.reg.x||a.reg.y!=b.reg.y||a.reg.sp!=b.reg.sp||a.getP()!=b.getP()||(b.reg.a|unsigned(b.reg.x)<<8)!=expected||b.reg.y!=y||a.reads!=1||b.reads!=1||a.writes!=(mode==1?2:1)||b.writes!=a.writes||!a.valid||!b.valid||a.bus!=b.bus||std::memcmp(a.memory+0x100,b.memory+0x100,256))return 3;unsigned gain=a.clock-b.clock;if(mode<2||mode==3){unsigned expectedGain=input<128&&base!=0x20f6?3:2;if(gain!=expectedGain)return 4;}else if(gain)return 5;minGain=std::min(minGain,gain);maxGain=std::max(maxGain,gain);++cases;cyclesA+=a.clock;cyclesB+=b.clock;}std::printf("{\"cases\":%llu,\"cycles\":[%llu,%llu],\"gain_range\":[%u,%u]}\n",(unsigned long long)cases,(unsigned long long)cyclesA,(unsigned long long)cyclesB,minGain,maxGain);}
