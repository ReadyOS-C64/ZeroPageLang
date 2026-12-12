#include "zeropage_peddle.cpp"
#include <array>
#include <vector>
#include <cstdio>
#include <cstring>
struct Event {unsigned at,value; bool operator==(const Event&)const=default;};
class CPU:public ZeroPagePeddleMachine {public:std::vector<Event>writes;bool audit=false;void write(peddle::u16 at,peddle::u8 value)override{if(audit)writes.push_back({at,value});ZeroPagePeddleMachine::write(at,value);}uint64_t state(){return reg.a|(uint64_t(reg.x)<<8)|(uint64_t(reg.y)<<16)|(uint64_t(getP())<<24)|(uint64_t(reg.sp)<<32);} };
int main(){CPU a,b;std::memset(a.memory,0,65536);std::memset(b.memory,0,65536);uint64_t pairs=0,cycles[2]{};
 for(unsigned live=0;live<2;++live){
  // Actual full word publications and two distinct private cleanup stores.
  std::vector<unsigned char>old={0x8d,0x00,0x20,0x8e,0x01,0x20,0xa9,0xff,0x85,0xf7,0xa9,0x80,0x8d,0x05,0xc8,0xad,0x00,0x20,0xae,0x01,0x20};
  std::vector<unsigned char>now={0x8d,0x00,0x20,0x8e,0x01,0x20,0xa0,0xff,0x84,0xf7,0xa0,0x80,0x8c,0x05,0xc8};
  if(live){now.push_back(0xe8);now.push_back(0xca);} // exact LDX-high NZ restoration
  // NZ consumer branches must pick the same path. Both branches kill Y.
  std::vector<unsigned char>tail=live?std::vector<unsigned char>{0xf0,0x05,0xa0,0x55,0x4c,0x80,0x10,0xa0,0xaa,0x4c,0x80,0x10}:std::vector<unsigned char>{0x18,0x69,0x03,0xa8,0x4c,0x80,0x10};
  old.insert(old.end(),tail.begin(),tail.end());now.insert(now.end(),tail.begin(),tail.end());std::copy(old.begin(),old.end(),a.memory+0x1000);std::copy(now.begin(),now.end(),b.memory+0x1000);
  for(unsigned word=0;word<65536;++word)for(unsigned flags=0;flags<16;++flags)for(unsigned yedge=0;yedge<2;++yedge){unsigned status=0x20|(flags&1)|((flags&2)<<5)|((flags&4)<<1)|((flags&8)>>1)|((word>>6)&0x82),sp=(word+flags*13+yedge*127)&255;
   for(CPU*m:{&a,&b}){m->audit=false;m->resetCpu();m->clock=0;m->writes.clear();m->memory[0x2000]=0x5a;m->memory[0x2001]=0xa5;m->memory[0xf7]=0x33;m->memory[0xc805]=0x77;m->reg.a=word&255;m->reg.x=word>>8;m->reg.y=yedge?255:0;m->reg.sp=sp;m->setP(status);m->setPc(0x1000);m->audit=true;unsigned steps=0;while(m->reg.pc!=0x1080&&steps++<20)m->stepInstruction();m->audit=false;if(steps>=20)return 2;}
   if(a.state()!=b.state()||a.writes!=b.writes||a.memory[0x2000]!=(word&255)||a.memory[0x2001]!=(word>>8)||a.memory[0xf7]!=255||a.memory[0xc805]!=128){std::fprintf(stderr,"failed mode%u word%u flags%u y%u\n",live,word,status,yedge);return 3;}
   for(unsigned at:{0x2000u,0x2001u,0xf7u,0xc805u})if(a.memory[at]!=b.memory[at])return 4;
   cycles[0]+=a.clock;cycles[1]+=b.clock;++pairs;
  }
 }
 std::printf("{\"status\":\"green\",\"pairs\":%llu,\"cycles\":[%llu,%llu],\"word_values_per_mode\":65536,\"cvdi_combinations\":16,\"initial_y_edges\":2,\"nz_modes\":2,\"scope\":\"Real NMOS instructions, identical ordered writes and full raw CPU after actual common Y/NZ kill; no state repair or masks. C/V/D/I combinations exhaustive per word/Y/mode, initial NZ and hardware SP rotate per case. D-set tests are supplemental packet tests, not a source ABI change.\"}\n",(unsigned long long)pairs,(unsigned long long)cycles[0],(unsigned long long)cycles[1]);
}
