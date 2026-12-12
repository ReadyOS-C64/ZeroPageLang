#include "zeropage_peddle.cpp"
#include <array>
#include <cstdio>
#include <fstream>
#include <iterator>
#include <map>
#include <tuple>
using Event=std::tuple<unsigned,unsigned,unsigned,uint64_t>;
struct Pub{unsigned byte,reg;};struct Read{unsigned addr,role;};
class Kernel:public ZeroPagePeddleMachine{
public:
 unsigned origin,end,entry,kind,ip=0,sp0=0,drop=0,lo=0,rhs=0;bool valid=true,inject=false;std::vector<uint8_t>image;std::map<unsigned,std::vector<Pub>>pubs;std::map<unsigned,Read>reads;std::vector<Event>events;std::array<int,2>operands;unsigned effective=0;std::array<unsigned,2>operandHits{};
 bool load(const char*path){std::ifstream f(path,std::ios::binary);std::vector<uint8_t>p{std::istreambuf_iterator<char>(f),{}};if(p.size()<3)return false;origin=p[0]|unsigned(p[1])<<8;image.assign(p.begin()+2,p.end());end=origin+image.size();for(unsigned i=0;i<65536;++i)memory[i]=(i*29)^(i>>8)^0x73;std::memcpy(memory+origin,image.data(),image.size());return true;}
 uint64_t cpu()const{return unsigned(reg.a)|(uint64_t(reg.x)<<8)|(uint64_t(reg.y)<<16)|(uint64_t(getP())<<24)|(uint64_t(reg.sp)<<32);}
 unsigned value(unsigned r)const{return r==0?reg.a:r==1?reg.x:r==2?reg.y:getP()&1;}
 bool run(unsigned x,unsigned y,unsigned p,unsigned sp){resetCpu();clock=0;setPc(entry);reg.a=(x*73+y*29)^0x56;reg.x=y;reg.y=(x*17+p)^0xa7;setP(p);reg.sp=sp;sp0=sp;memory[0x100+sp+1]=255;memory[0x100+sp+2]=0xcd;events.clear();valid=true;operands.fill(-1);operandHits.fill(0);if(lo)memory[lo]=x;if(rhs)memory[rhs]=y;if(kind==0){memory[lo-1]=x^255;memory[rhs-1]=y^255;}if(kind==1){reg.a=x;reg.x=y;}
  for(unsigned n=0;n<100&&reg.pc!=0xce00&&valid;++n){
   if(reg.pc<origin||reg.pc>=end)return false;
   if(auto it=pubs.find(reg.pc);it!=pubs.end())for(auto pub:it->second){events.emplace_back(2,inject?1:0,pub.byte,value(pub.reg));if(kind==1)events.emplace_back(3,0,pub.byte,cpu());}
   ip=reg.pc;unsigned op=memory[ip];effective=0;
   if(op==0xad||op==0x6d||op==0x2d||op==0x0d||op==0x4d)effective=memory[ip+1]|unsigned(memory[ip+2])<<8;
   if(kind==0&&op==0x8a){operands[1]=reg.x;++operandHits[1];}
   stepInstruction();
  }
  return valid&&reg.pc==0xce00&&reg.sp==sp+2;
 }
protected:
 uint8_t read(peddle::u16 a)override{auto v=ZeroPagePeddleMachine::read(a);if(a==effective){if(auto it=reads.find(ip);it!=reads.end()){if(it->second.addr!=a||it->second.role>1)valid=false;else{operands[it->second.role]=v;++operandHits[it->second.role];}}else events.emplace_back(4,a==lo?0:a==rhs?1:a,0,v);}else if(a>=0x100&&a<0x200)events.emplace_back(6,a,0,v);else if(a>=0xd000)events.emplace_back(10,a,0,v);return v;}
 void write(peddle::u16 a,peddle::u8 v)override{if(!(kind==1&&a>=drop&&a<drop+2))events.emplace_back(5,kind==0&&a==rhs?1:a,0,v);ZeroPagePeddleMachine::write(a,v);}
};
int main(int argc,char**argv){if(argc<4)return 2;Kernel a,b;if(!a.load(argv[1])||!b.load(argv[2]))return 3;std::ifstream f(argv[3]);unsigned kind,saved,n;f>>kind>>a.entry>>b.entry>>saved>>a.lo>>b.lo>>a.rhs>>b.rhs>>a.drop>>b.drop;a.kind=b.kind=kind;f>>n;for(unsigned i=0;i<n;++i){unsigned ph,pc;Pub p;f>>ph>>pc>>p.byte>>p.reg;(ph?b:a).pubs[pc].push_back(p);}f>>n;for(unsigned i=0;i<n;++i){unsigned ph,pc;Read r;f>>ph>>pc>>r.addr>>r.role;(ph?b:a).reads[pc]=r;}if(!f)return 4;if(argc>4)b.inject=true;
 uint64_t pairs=0;auto run=[&](unsigned x,unsigned y,unsigned p){constexpr unsigned contexts[]={16,127,241,249};unsigned sp=contexts[pairs&3];if(!a.run(x,y,p,sp)||!b.run(x,y,p,sp))return false;bool same=a.cpu()==b.cpu();if(!same||a.events!=b.events||a.clock-b.clock!=saved||(kind==0&&(a.operands!=b.operands||a.operandHits!=std::array<unsigned,2>{1,1}||b.operandHits!=std::array<unsigned,2>{1,1}))){std::fprintf(stderr,"mismatch x=%u y=%u p=%u rawCPU=%u cycles=%llu/%llu events=%zu/%zu operands=%d,%d/%d,%d\n",x,y,p,same,(unsigned long long)a.clock,(unsigned long long)b.clock,a.events.size(),b.events.size(),a.operands[0],a.operands[1],b.operands[0],b.operands[1]);return false;}for(unsigned i=0;i<2;++i){if(a.memory[a.lo-1+i] != b.memory[b.lo-1+i] && kind==0)return false;}
 ++pairs;return true;};
 for(unsigned x=0;x<256;++x)for(unsigned y=0;y<256;++y)for(unsigned bits=0;bits<16;++bits){unsigned p=0x20|(bits&1)|((bits&2)<<1)|((bits&4)<<1)|((bits&8)<<3)|((x^y)&0x92);if(!run(x,y,p))return 5;}
 for(unsigned x=0;x<256;++x)for(unsigned p=0;p<256;++p)if(!run(x,((p*73)^x)&255,p))return 6;
 std::printf("{\"status\":\"green\",\"pairs\":%llu,\"cycles_saved_per_pair\":%u}\n",(unsigned long long)pairs,saved);
}
