#include "zeropage_peddle.cpp"
#include <array>
#include <cstdio>
#include <fstream>
#include <iterator>
struct Write{unsigned address,value;bool operator==(const Write&)const=default;};
class Probe:public ZeroPagePeddleMachine{
public:
 std::vector<Write>writes;
 bool load(const char*name){std::ifstream f(name,std::ios::binary);std::vector<uint8_t>b((std::istreambuf_iterator<char>(f)),{});if(b.size()<3)return false;std::memset(memory,0x73,65536);unsigned origin=b[0]|unsigned(b[1])<<8;std::memcpy(memory+origin,b.data()+2,b.size()-2);return true;}
 bool run(unsigned entry,unsigned value,unsigned other){resetCpu();clock=0;setPc(entry);reg.a=value;reg.x=value>>8;reg.y=(value>>5)^other;reg.sp=0xf9;setP(0x20|((value^other)&0xc7));memory[0x1fa]=0xff;memory[0x1fb]=0xcd;memory[0xc810]=other;memory[0xc811]=other>>8;memory[0xc820]=0xa5;memory[0xc821]=0x5a;writes.clear();for(unsigned i=0;i<64&&reg.pc!=0xce00;++i)stepInstruction();return reg.pc==0xce00&&reg.sp==0xfb;}
 bool same(const Probe&o)const{return reg.a==o.reg.a&&reg.x==o.reg.x&&reg.y==o.reg.y&&reg.sp==o.reg.sp&&getP()==o.getP()&&writes==o.writes&&!std::memcmp(memory+0xc800,o.memory+0xc800,256);}
 unsigned result()const{return reg.a|(unsigned(reg.x)<<8);}
 unsigned status()const{return getP();}
protected:
 void write(peddle::u16 address,peddle::u8 value)override{writes.push_back({address,value});ZeroPagePeddleMachine::write(address,value);}
};
int main(int argc,char**argv){if(argc!=6)return 2;Probe before,after;if(!before.load(argv[1])||!after.load(argv[2]))return 3;unsigned oldEntry=std::stoul(argv[3]),newEntry=std::stoul(argv[4]),mode=std::stoul(argv[5]);uint64_t cases=0,oldCycles=0,newCycles=0;long long minimum=999,maximum=-999;
 auto check=[&](unsigned value,unsigned other){if(!before.run(oldEntry,value,other)||!after.run(newEntry,value,other))return false;unsigned left=value,right=other;if(mode==1||mode==2)right=value;if(mode==3)left=right=(value*2)&65535;if(mode==4)right=0x80ff;if(mode==5)right=other&255;if(mode==6)right=(other&0xff00)|255;if(mode==7)right=(other&255)|0x8000;unsigned wide=left+right,result=wide&65535;bool overflow=(~(left^right)&(left^result)&0x8000)!=0;if(mode==1)overflow=false;unsigned flags=(wide>65535?1:0)|((result&255)==0?2:0)|(result&0x80)|(overflow?0x40:0);
 if(!before.same(after)||after.result()!=result||after.reg.y!=(result&255)||(after.status()&0xc3)!=flags||after.clock>before.clock){std::fprintf(stderr,"word mismatch mode=%u value=%u other=%u result=%u/%u P=%u/%u expected=%u flags=%u\n",mode,value,other,before.result(),after.result(),before.status(),after.status(),result,flags);return false;}++cases;oldCycles+=before.clock;newCycles+=after.clock;auto gain=static_cast<long long>(before.clock)-static_cast<long long>(after.clock);minimum=std::min(minimum,gain);maximum=std::max(maximum,gain);return true;};
 constexpr unsigned edges[]={0,1,2,127,128,254,255,256,257,511,0x7fff,0x8000,0x80ff,0xff00,0xfffe,0xffff};if(mode==0){for(auto edge:edges)for(unsigned value=0;value<65536;++value)if(!check(value,edge)||!check(edge,value))return 5;}else if(mode>=5){for(auto edge:edges)for(unsigned value=0;value<65536;++value)if(!check(value,edge))return 7;for(auto edge:edges)for(unsigned byte=0;byte<256;++byte)if(!check(edge,mode==6?byte<<8:byte))return 8;}else for(unsigned value=0;value<65536;++value)if(!check(value,0x6973))return 6;
 std::printf("{\"cases\":%llu,\"cycles\":[%llu,%llu],\"gain_range\":[%lld,%lld]}\n",(unsigned long long)cases,(unsigned long long)oldCycles,(unsigned long long)newCycles,minimum,maximum);}
