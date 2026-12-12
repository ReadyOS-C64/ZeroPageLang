#include "zeropage_peddle.cpp"
#include <array>
#include <cstdio>
#include <fstream>
#include <iterator>
#include <vector>
struct Output{unsigned address,value;bool operator==(const Output&)const=default;};
class Source:public ZeroPagePeddleMachine{
public:
 unsigned entry=0,callee=0,calleeEnd=0,fpAt=0,spAt=0,base=0,capacity=0,frameSize=0,origin=0,end=0,ga=0,gb=0,gn=0,pc=0,op=0,oldSp=0,oldA=0,hwWrites=0,entries=0,exits=0,roots=0,peak=0;
 bool audit=false,valid=true;uint64_t parameterBytes=0,calls=0,cycles=0;std::array<unsigned char,65536>initial{};std::array<bool,65536>allowed{},code{};std::array<bool,5>reads{};std::vector<Output>outputs;std::vector<uint64_t>boundaries;
 struct Ret{unsigned pc,sp;};std::vector<Ret>returns;struct Frame{unsigned fp,n,parent;};std::vector<Frame>frames;
 unsigned word(unsigned p)const{return memory[p]|unsigned(memory[p+1])<<8;}
 uint64_t cpu()const{return unsigned(reg.a)|(uint64_t(reg.x)<<8)|(uint64_t(reg.y)<<16)|(uint64_t(getP())<<24)|(uint64_t(reg.sp)<<32);}
 unsigned oracle(unsigned n)const{unsigned s=(ga+gb+gb+ga)&65535;while(n--)s=(s+gb-ga)&65535;return s;}
 bool params(Frame f){parameterBytes+=5;return word(f.fp)==ga&&word(f.fp+2)==gb&&memory[f.fp+4]==f.n;}
 bool load(const char*path){std::ifstream in(path,std::ios::binary);std::vector<unsigned char>raw{std::istreambuf_iterator<char>(in),{}};if(raw.size()<3)return false;origin=raw[0]|unsigned(raw[1])<<8;end=origin+raw.size()-2;if(origin!=0x801||end>=0x3000)return false;for(unsigned a=0;a<65536;++a)initial[a]=(a*29)^(a>>8)^0x73;std::copy(raw.begin()+2,raw.end(),initial.begin()+origin);initial[0]=0x2f;initial[1]=0x37;return true;}
 bool run(unsigned a,unsigned b,unsigned n,unsigned flags,unsigned sp){
  audit=false;std::memcpy(memory,initial.data(),65536);resetCpu();clock=0;setP(flags);reg.a=(a^n^0x59);reg.x=(b>>8)^0xa6;reg.y=(a*37+b)^0x37;reg.sp=sp;setPc(0x3000);memory[0x3000]=0x20;memory[0x3001]=entry;memory[0x3002]=entry>>8;memory[0x3003]=0x60;memory[0x100+sp+1]=0xff;memory[0x100+sp+2]=0xcd;memory[0xc100]=a;memory[0xc101]=a>>8;memory[0xc102]=b;memory[0xc103]=b>>8;memory[0xc104]=n;
  ga=a;gb=b;gn=n;valid=true;entries=exits=roots=peak=0;reads.fill(false);frames.clear();returns.clear();returns.push_back({0xcdff,sp+2});outputs.clear();boundaries.clear();
  for(unsigned step=0;step<20000&&reg.pc!=0xce00&&valid;++step){
   if(!code[reg.pc]&&reg.pc!=0x3000&&reg.pc!=0x3003)return false;peak=std::max(peak,(sp-unsigned(reg.sp))&255);
   if(reg.pc==callee){unsigned parent=frames.empty()?base:frames.back().fp,expectedFp=frames.empty()?base:frames.back().fp+frameSize+2,expectedN=frames.empty()?gn:frames.back().n-1;Frame f{word(fpAt),expectedN,parent};if(frames.empty())++roots;if(f.fp!=expectedFp||f.fp+frameSize>base+capacity||word(spAt)!=f.fp+frameSize||(f.fp!=base&&word(f.fp-2)!=parent)||!params(f))return false;frames.push_back(f);boundaries.push_back(cpu());++entries;}
   pc=reg.pc;op=memory[pc];oldSp=reg.sp;oldA=reg.a;hwWrites=0;
   if(op==0x20){if(!code[word(pc+1)])return false;returns.push_back({pc+2,oldSp});}
   if(op==0x60){if(returns.empty()||word(0x100+oldSp+1)!=returns.back().pc)return false;if(pc>=callee&&pc<calleeEnd){if(frames.empty())return false;auto f=frames.back();if(!params(f)||word(fpAt)!=f.fp||word(spAt)!=f.fp+frameSize||(f.fp!=base&&word(f.fp-2)!=f.parent)||(unsigned(reg.a)|(unsigned(reg.x)<<8))!=oracle(f.n))return false;boundaries.push_back(cpu());frames.pop_back();++exits;++calls;}}
   if(op==0)return false;unsigned popped=memory[0x100+oldSp+1];audit=true;stepInstruction();audit=false;
   if(op==0x20&&(hwWrites!=2||reg.sp!=((oldSp-2)&255)||word(0x100+reg.sp+1)!=pc+2))return false;
   if(op==0x48&&(hwWrites!=1||reg.sp!=((oldSp-1)&255)))return false;
   if(op==0x68&&(reg.a!=popped||reg.sp!=((oldSp+1)&255)))return false;
   if(op==0x60){auto r=returns.back();if(reg.pc!=r.pc+1||reg.sp!=r.sp)return false;returns.pop_back();}
  }
  if(!valid||reg.pc!=0xce00||reg.sp!=sp+2||!returns.empty()||!frames.empty()||roots!=2||entries!=2*(gn+1)||exits!=entries||outputs.size()!=4||word(fpAt)!=base||word(spAt)!=base)return false;
  for(unsigned i=0;i<5;++i)if(!reads[i]||memory[0xc100+i]!=(i<2?((ga>>(8*i))&255):i<4?((gb>>(8*(i-2)))&255):gn))return false;
  for(unsigned i=0;i<4;++i)if(outputs[i].address!=0xc110+i%2||outputs[i].value!=((oracle(gn)>>(8*(i%2)))&255))return false;
  for(unsigned p=sp+1;p<256;++p){unsigned expected=p==sp+1?0xff:p==sp+2?0xcd:initial[0x100+p];if(memory[0x100+p]!=expected)return false;}
  if(memory[base-1]!=initial[base-1]||memory[base+capacity]!=initial[base+capacity])return false;cycles+=clock;return true;
 }
protected:
 peddle::u8 read(peddle::u16 at)override{if(audit){if(at>=0xd000)valid=false;if(at>=0xc100&&at<0xc105)reads[at-0xc100]=true;}return ZeroPagePeddleMachine::read(at);}
 void write(peddle::u16 at,peddle::u8 value)override{
  if(audit){if(at>=0x100&&at<0x200){if(op==0x20){unsigned byte=hwWrites==0?1:0;if(hwWrites>=2||at!=0x100+((oldSp-hwWrites)&255)||value!=(((pc+2)>>(8*byte))&255))valid=false;}else if(op==0x48){if(at!=0x100+oldSp||value!=oldA||hwWrites)valid=false;}else valid=false;++hwWrites;}
   else if(at>=0xc110&&at<0xc112)outputs.push_back({unsigned(at),unsigned(value)});else if(!allowed[at])valid=false;
  }ZeroPagePeddleMachine::write(at,value);
 }
};
unsigned status(unsigned bits){return 0x20|(bits&7)|((bits&8)<<3)|((bits&16)<<3);}
int main(int argc,char**argv){if(argc!=4)return 2;Source a,b;if(!a.load(argv[1])||!b.load(argv[2]))return 3;std::ifstream plan(argv[3]);for(auto*m:{&a,&b}){if(!(plan>>m->entry>>m->callee>>m->calleeEnd>>m->fpAt>>m->spAt>>m->base>>m->capacity>>m->frameSize))return 4;for(unsigned pass=0;pass<2;++pass){unsigned n;if(!(plan>>n))return 4;for(unsigned i=0;i<n;++i){unsigned lo,hi;if(!(plan>>lo>>hi)||lo>hi||hi>65536)return 4;for(unsigned p=lo;p<hi;++p)(pass?m->code:m->allowed)[p]=true;}}}
 uint64_t pairs=0;unsigned maxA=0,maxB=0;auto run=[&](unsigned x,unsigned y,unsigned n,unsigned flags){constexpr unsigned contexts[]={32,127,241,247};unsigned sp=contexts[pairs&3];if(!a.run(x,y,n,flags,sp)||!b.run(x,y,n,flags,sp)||a.outputs!=b.outputs){std::fprintf(stderr,"execution/source failure a=%u b=%u n=%u valid=%u/%u roots=%u/%u entries=%u/%u exits=%u/%u\n",x,y,n,a.valid,b.valid,a.roots,b.roots,a.entries,b.entries,a.exits,b.exits);return false;}if(a.cpu()!=b.cpu()||a.boundaries!=b.boundaries){std::fprintf(stderr,"raw recursive CPU mismatch a=%u b=%u n=%u final=%u boundaries=%u\n",x,y,n,a.cpu()==b.cpu(),a.boundaries==b.boundaries);return false;}maxA=std::max(maxA,a.peak);maxB=std::max(maxB,b.peak);++pairs;return true;};
 for(unsigned x=0;x<65536;++x)for(unsigned n=0;n<4;++n)if(!run(x,(x*109+33024)&65535,n,status((x^n)&31)))return 5;
 constexpr unsigned edges[]={0,1,127,128,255,256,257,32767,32768,33023,33024,33025,65279,65280,65534,65535};for(unsigned x:edges)for(unsigned y:edges)for(unsigned n=0;n<4;++n)for(unsigned f=0;f<32;++f)if(!run(x,y,n,status(f)))return 5;
 std::printf("{\"status\":\"green\",\"pairs\":%llu,\"real_recursive_calls_per_phase\":[%llu,%llu],\"full_parameter_bytes_per_phase\":[%llu,%llu],\"whole_program_hw_peak\":[%u,%u],\"actual_cycles\":[%llu,%llu]}\n",(unsigned long long)pairs,(unsigned long long)a.calls,(unsigned long long)b.calls,(unsigned long long)a.parameterBytes,(unsigned long long)b.parameterBytes,maxA,maxB,(unsigned long long)a.cycles,(unsigned long long)b.cycles);
}
