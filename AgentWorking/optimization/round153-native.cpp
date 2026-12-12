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
 unsigned origin=0,end=0,sp=0;std::vector<uint8_t> image;std::array<uint8_t,65536> seeded{};std::vector<Access> bus;
 bool load(const char* path){std::ifstream f(path,std::ios::binary);std::vector<uint8_t> p((std::istreambuf_iterator<char>(f)),{});if(p.size()<3)return false;origin=p[0]|unsigned(p[1])<<8;end=origin+p.size()-2;if(end>=0xc000)return false;image.assign(p.begin()+2,p.end());for(unsigned i=0;i<65536;++i)seeded[i]=(i*29)^(i>>8)^0x73;seeded[0]=0x2f;seeded[1]=0x37;return true;}
 bool run(unsigned entry,unsigned input,unsigned flags,unsigned source,const std::vector<Section>& sections,bool current){std::memcpy(memory,seeded.data(),65536);std::memcpy(memory+origin,image.data(),image.size());for(auto section:sections)std::memset(memory+(current?section.newAddress:section.oldAddress),0xa5,section.size);resetCpu();clock=0;setPc(entry);sp=(input^(input>>8)^flags)&255;reg.sp=sp;reg.a=input^0x56;reg.x=(input>>8)^0x9b;reg.y=(input*57)^0xa7;setP(flags);memory[0x100+((sp+1)&255)]=0xff;memory[0x100+((sp+2)&255)]=0xcd;memory[source]=input;memory[source+1]=input>>8;bus.clear();for(unsigned i=0;i<600&&reg.pc!=0xce00;++i){if(reg.pc<origin||reg.pc>=end)return false;stepInstruction();}return reg.pc==0xce00&&reg.sp==((sp+2)&255);}
 bool sameRam(const Probe& other,const std::vector<Section>& sections)const {unsigned top=std::max(end,other.end);if(origin!=other.origin||std::memcmp(memory,other.memory,origin)||std::memcmp(memory+top,other.memory+top,65536-top))return false;for(auto s:sections)if(std::memcmp(memory+s.oldAddress,other.memory+s.newAddress,s.size))return false;return true;}
protected:
 peddle::u8 read(peddle::u16 a)override{auto v=ZeroPagePeddleMachine::read(a);if(a>=0xc000&&a<0xd000)bus.push_back({a,v,false});return v;}
 void write(peddle::u16 a,peddle::u8 v)override{if(a>=0xc000&&a<0xd000)bus.push_back({a,v,true});ZeroPagePeddleMachine::write(a,v);}
};
int main(int argc,char**argv){if(argc!=4)return 2;Probe old,now;if(!old.load(argv[1])||!now.load(argv[2]))return 3;unsigned oe,ne,source,target,count;std::ifstream plan(argv[3]);if(!(plan>>oe>>ne>>source>>target>>count))return 4;std::vector<Section> sections(count);for(auto&s:sections)if(!(plan>>s.oldAddress>>s.newAddress>>s.size))return 4;uint64_t pairs=0,removed=0;long long gain=-1;
 for(unsigned input=0;input<65536;++input)for(unsigned d:{0,8}){unsigned flags=0x20|d|(input&0xc7);if(!old.run(oe,input,flags,source,sections,false)||!now.run(ne,input,flags,source,sections,true))return 5;
  if(old.reg.a!=now.reg.a||old.reg.x!=now.reg.x||old.reg.y!=now.reg.y||old.reg.sp!=now.reg.sp||old.getP()!=now.getP()||(now.reg.a|(unsigned(now.reg.x)<<8))!=input||(now.memory[target]|(unsigned(now.memory[target+1])<<8))!=input)return 6;
  std::vector<Access> kept;unsigned elided=0;const unsigned highDummy=(target&0xff00)|((target+1)&255);
  for(auto e:old.bus){if(!e.write&&(e.address==target||e.address==highDummy)){++elided;continue;}kept.push_back(e);}
  if(elided!=2||kept!=now.bus){std::fprintf(stderr,"bus input=%u flags=%u events=%zu/%zu elided=%u\n",input,flags,old.bus.size(),now.bus.size(),elided);return 7;}
  std::vector<Access> writes;for(auto e:now.bus)if(e.write)writes.push_back(e);if(writes.size()!=2||writes[0].address!=target||writes[1].address!=target+1||writes[0].value!=(input&255)||writes[1].value!=(input>>8))return 8;
  // Only the inactive byte formerly used by the two word-load spills differs.
  if(old.memory[0x100+old.sp]!=(input&255)||now.memory[0x100+now.sp]!=now.seeded[0x100+now.sp])return 9;old.memory[0x100+old.sp]=now.memory[0x100+now.sp];if(!old.sameRam(now,sections))return 10;
  long long delta=old.clock-now.clock;if(gain<0)gain=delta;if(delta!=gain||gain<=0)return 11;removed+=elided;++pairs;
 }
 std::printf("{\"pairs\":%llu,\"decimal_pairs\":%llu,\"elided_output_ram_reads\":%llu,\"cycles_saved_per_call\":%lld}\n",(unsigned long long)pairs,(unsigned long long)(pairs/2),(unsigned long long)removed,gain);
}
