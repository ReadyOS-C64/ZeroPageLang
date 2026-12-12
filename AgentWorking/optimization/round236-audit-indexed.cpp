#include "zeropage_peddle.cpp"
#include <array>
#include <fstream>
#include <iterator>
#include <vector>
#include <cstdio>
struct Event{unsigned address,value;bool operator==(const Event&)const=default;};
class Probe:public ZeroPagePeddleMachine{
public:
 std::array<unsigned char,65536>initial{};std::vector<Event>reads,writes;bool audit=false;
 bool load(const char*path){std::ifstream f(path,std::ios::binary);std::vector<unsigned char>b{std::istreambuf_iterator<char>(f),{}};if(b.size()<3||b[0]!=1||b[1]!=8)return false;for(unsigned i=0;i<65536;++i)initial[i]=(i*29)^(i>>8)^0x73;std::copy(b.begin()+2,b.end(),initial.begin()+0x801);return true;}
 uint64_t cpu()const{return unsigned(reg.a)|(uint64_t(reg.x)<<8)|(uint64_t(reg.y)<<16)|(uint64_t(getP())<<24)|(uint64_t(reg.sp)<<32);}
 bool run(unsigned pc,unsigned base,unsigned index,unsigned flags,unsigned store){audit=false;std::memcpy(memory,initial.data(),65536);resetCpu();clock=0;reg.a=flags^0x59;reg.x=store?index:0x9b;reg.y=store?0xa7:index;reg.sp=flags&1?127:241;setP(flags);setPc(pc);reads.clear();writes.clear();unsigned a=reg.a;unsigned expected=initial[base+index];audit=true;stepInstruction();audit=false;if(reg.pc!=pc+3)return false;if(store)return writes==std::vector<Event>{{base+index,a}}&&memory[base+index]==a&&reg.a==a;return writes.empty()&&reg.a==expected;}
protected:
 peddle::u8 read(peddle::u16 at)override{auto v=ZeroPagePeddleMachine::read(at);if(audit)reads.push_back({at,v});return v;}
 void write(peddle::u16 at,peddle::u8 value)override{if(audit)writes.push_back({at,value});ZeroPagePeddleMachine::write(at,value);}
};
unsigned status(unsigned bits){return 0x20|(bits&15)|((bits&16)<<2)|((bits&32)<<2);}
int main(int argc,char**argv){if(argc!=4)return 2;Probe a,b;if(!a.load(argv[1])||!b.load(argv[2]))return 3;std::ifstream plan(argv[3]);unsigned n,first,end;if(!(plan>>first>>end>>n)||n!=2)return 4;uint64_t pairs=0,ignoredValues=0,allReads=0,dataChecks=0;
 for(unsigned i=0;i<n;++i){unsigned pc,base,store;if(!(plan>>pc>>base>>store))return 4;if(a.initial[pc]!=(store?0x9d:0xb9)||a.initial[pc+1]!=(base&255)||a.initial[pc+2]!=(base>>8)||std::memcmp(a.initial.data()+pc,b.initial.data()+pc,3)||base<end||base+255>=0x8000)return 4;
  for(unsigned index=0;index<256;++index)for(unsigned bits=0;bits<64;++bits){unsigned flags=status(bits),dummy=(base&0xff00)|((base+index)&255);if(!a.run(pc,base,index,flags,store)||!b.run(pc,base,index,flags,store)||a.cpu()!=b.cpu()||a.clock!=b.clock||a.writes!=b.writes||a.reads.size()!=b.reads.size())return 5;
   bool dataRead=false;for(unsigned r=0;r<a.reads.size();++r){auto x=a.reads[r],y=b.reads[r];if(x.address!=y.address)return 5;if(x.address==base+index)dataRead=true;if(x.value!=y.value){if(x.address!=dummy||x.address<first||x.address>=end)return 5;++ignoredValues;}++allReads;}
   if(!store&&!dataRead)return 5;++dataChecks;++pairs;
  }
 }
 if(!ignoredValues)return 6;
 std::printf("{\"status\":\"green\",\"pairs\":%llu,\"real_data_checks\":%llu,\"physical_reads\":%llu,\"changed_ignored_ordinary_dummy_values\":%llu,\"all_raw_cpu_cycles_real_data_writes_and_read_addresses_exact\":true}\n",(unsigned long long)pairs,(unsigned long long)dataChecks,(unsigned long long)allReads,(unsigned long long)ignoredValues);
}
