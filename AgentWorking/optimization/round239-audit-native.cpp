#include "zeropage_peddle.cpp"
#include <array>
#include <fstream>
#include <iterator>
#include <map>
#include <vector>
#include <cstdio>
struct Fn {unsigned id,first,last,stacked,size,offset;std::vector<unsigned>params;};
struct Park {unsigned first,last,restored,base,top;};
struct Output {unsigned address,value;bool operator==(const Output&)const=default;};
class Run:public ZeroPagePeddleMachine{
public:
 unsigned outputRepeats=1;unsigned entry,base,capacity,fpAt,spAt,origin,end,op,pc,oldSp,oldA,hwWrites,peak;bool current=false,auditing=false,valid=true;
 std::array<unsigned char,65536>initial{};std::array<unsigned,65536>logical{};std::array<bool,65536>allowed{},code{};std::vector<Fn>functions;std::vector<Park>parks;
 std::vector<uint64_t>trace;std::vector<Output>outputs,writes;std::array<bool,16>inputs{};
 struct Ret{unsigned pc,sp;};std::vector<Ret>returns;
 uint64_t cycles=0,calls=0,boundaries=0,parameterBytes=0,parkChecks=0,spWrites=0;
 unsigned word(unsigned at)const{return memory[at]|unsigned(memory[at+1])<<8;}
 uint64_t cpu()const{return unsigned(reg.a)|(uint64_t(reg.x)<<8)|(uint64_t(reg.y)<<16)|(uint64_t(getP())<<24)|(uint64_t(reg.sp)<<32);}
 const Fn*owner(unsigned p){for(auto&f:functions)if(p>=f.first&&p<f.last)return &f;return nullptr;}
 bool boundary(const Fn&f,bool exit){
  trace.push_back(f.id*2+exit);trace.push_back(cpu());++boundaries;
  if(f.first==entry&&!exit)return true;
  unsigned fp=word(fpAt),sp=word(spAt);trace.push_back(fp);trace.push_back(sp);
  if(f.stacked){if(fp!=base+f.offset||fp+f.size>base+capacity||sp!=fp+f.size)return false;for(unsigned byte:f.params){trace.push_back(memory[fp+byte]);++parameterBytes;}}
  return true;
 }
 bool load(const char*path,std::istream&plan){
  std::ifstream in(path,std::ios::binary);std::vector<unsigned char>raw{std::istreambuf_iterator<char>(in),{}};if(raw.size()<3)return false;origin=raw[0]|unsigned(raw[1])<<8;end=origin+raw.size()-2;if(origin!=0x801||end>=0x3000)return false;
  for(unsigned a=0;a<65536;++a){initial[a]=(a*29)^(a>>8)^0x73;logical[a]=a;}std::copy(raw.begin()+2,raw.end(),initial.begin()+origin);initial[0]=0x2f;initial[1]=0x37;
  if(!(plan>>entry>>base>>capacity>>fpAt>>spAt))return false;unsigned n;if(!(plan>>n))return false;
  for(unsigned i=0;i<n;++i){Fn f;unsigned p;if(!(plan>>f.id>>f.first>>f.last>>f.stacked>>f.size>>f.offset>>p))return false;for(unsigned j=0;j<p;++j){unsigned b;if(!(plan>>b))return false;f.params.push_back(b);}functions.push_back(f);}
  for(unsigned pass=0;pass<2;++pass){if(!(plan>>n))return false;for(unsigned i=0;i<n;++i){unsigned a,b;if(!(plan>>a>>b)||a>b||b>65536)return false;for(unsigned p=a;p<b;++p)(pass?code:allowed)[p]=true;}}
  if(!(plan>>n))return false;for(unsigned i=0;i<n;++i){Park p;if(!(plan>>p.first>>p.last>>p.restored>>p.base>>p.top))return false;parks.push_back(p);}if(!(plan>>n))return false;for(unsigned i=0;i<n;++i){unsigned lo,hi,id;if(!(plan>>lo>>hi>>id)||lo>hi||hi>65536)return false;for(unsigned at=lo;at<hi;++at)logical[at]=0x10000000+(id<<16)+(at-lo);}if(!(plan>>outputRepeats)||outputRepeats<1||outputRepeats>2)return false;return true;
 }
 bool run(const std::vector<unsigned>&input,const std::vector<unsigned>&expected,const std::vector<unsigned>&required,unsigned flags,unsigned initialSp){
  auditing=false;std::memcpy(memory,initial.data(),65536);resetCpu();clock=0;setP(flags);reg.a=0x59^(input.empty()?0:input[0]);reg.x=0xa6;reg.y=0x37;reg.sp=initialSp;setPc(0x3000);
  memory[0x3000]=0x20;memory[0x3001]=entry;memory[0x3002]=entry>>8;memory[0x3003]=0x60;memory[0x100+initialSp+1]=0xff;memory[0x100+initialSp+2]=0xcd;
  for(unsigned i=0;i<input.size();++i)memory[0xc100+i]=input[i];for(unsigned i=0;i<expected.size();++i)memory[0xc110+i]=expected[i]^255;
  valid=true;peak=0;trace.clear();outputs.clear();writes.clear();inputs.fill(false);returns.clear();returns.push_back({0xcdff,initialSp+2});
  for(unsigned steps=0;steps<1000000&&reg.pc!=0xce00&&valid;++steps){
   if(!code[reg.pc]&&reg.pc!=0x3000&&reg.pc!=0x3003)return false;peak=std::max(peak,(initialSp-unsigned(reg.sp))&255);
   for(auto&p:parks){unsigned expectedSp=0;if(reg.pc==p.first||reg.pc==p.last)expectedSp=p.top;else if(reg.pc==p.restored)expectedSp=p.base;if(expectedSp){++parkChecks;if(word(spAt)!=expectedSp)return false;}}
   for(auto&f:functions)if(reg.pc==f.first&&!boundary(f,false))return false;
   pc=reg.pc;op=memory[pc];oldSp=reg.sp;oldA=reg.a;hwWrites=0;
   if(op==0x20){if(!code[word(pc+1)])return false;returns.push_back({pc+2,oldSp});++calls;}
   if(op==0x60){if(returns.empty()||word(0x100+oldSp+1)!=returns.back().pc)return false;if(auto*f=owner(pc);f&&!boundary(*f,true))return false;}
   if(op==0)return false;unsigned popped=memory[0x100+oldSp+1];auditing=true;stepInstruction();auditing=false;
   if(op==0x20&&(hwWrites!=2||reg.sp!=((oldSp-2)&255)||word(0x100+reg.sp+1)!=pc+2))return false;
   if(op==0x48&&(hwWrites!=1||reg.sp!=((oldSp-1)&255)))return false;
   if(op==0x68&&(reg.a!=popped||reg.sp!=((oldSp+1)&255)))return false;
   if(op==0x60){auto r=returns.back();if(reg.pc!=r.pc+1||reg.sp!=r.sp)return false;returns.pop_back();}
  }
  if(!valid||reg.pc!=0xce00||reg.sp!=initialSp+2||!returns.empty()||word(fpAt)!=base||word(spAt)!=base||outputs.size()!=expected.size()*outputRepeats){std::fprintf(stderr,"terminal valid=%u pc=%x sp=%u/%u returns=%zu FP=%x SP=%x base=%x outputs=%zu/%zu\n",valid,reg.pc,reg.sp,initialSp+2,returns.size(),word(fpAt),word(spAt),base,outputs.size(),expected.size());return false;}
  for(unsigned i=0;i<input.size();++i)if(memory[0xc100+i]!=input[i]){std::fprintf(stderr,"input readonly %u\n",i);return false;}
  for(unsigned i:required)if(!inputs[i]){std::fprintf(stderr,"input unread %u\n",i);return false;}
  for(unsigned i=0;i<outputs.size();++i){unsigned at=i%expected.size();if(outputs[i].address!=0xc110+at||outputs[i].value!=expected[at]||memory[0xc110+at]!=expected[at]){std::fprintf(stderr,"output %u address=%x value=%u expected=%u RAM=%u\n",i,outputs[i].address,outputs[i].value,expected[at],memory[0xc110+at]);return false;}}

  for(unsigned p=initialSp+1;p<256;++p){unsigned x=p==initialSp+1?0xff:p==initialSp+2?0xcd:initial[0x100+p];if(memory[0x100+p]!=x)return false;}
  for(unsigned p:{base-1,base+capacity,0xc0ffU,0xc100U+unsigned(input.size()),0xc10fU,0xc110U+unsigned(expected.size())})if(memory[p]!=initial[p]){std::fprintf(stderr,"edge canary %x %u/%u\n",p,memory[p],initial[p]);return false;}
  cycles+=clock;return true;
 }
protected:
 peddle::u8 read(peddle::u16 address)override{if(auditing){if(address>=0xd000)valid=false;if(address>=0xc100&&address<0xc110)inputs[address-0xc100]=true;}return ZeroPagePeddleMachine::read(address);}
 void write(peddle::u16 address,peddle::u8 value)override{
  if(auditing){if(address>=0x100&&address<0x200){if(op==0x20){unsigned byte=hwWrites==0?1:0;if(hwWrites>=2||address!=0x100+((oldSp-hwWrites)&255)||value!=(((pc+2)>>(8*byte))&255))valid=false;}else if(op==0x48){if(address!=0x100+oldSp||value!=oldA||hwWrites)valid=false;}else valid=false;++hwWrites;}
   else if(address>=0xc110&&address<0xc120)outputs.push_back({unsigned(address),unsigned(value)});else if(!allowed[address])valid=false;
   if(address==spAt||address==spAt+1)++spWrites; if((address<0x100||address>=0x200)&&address!=spAt&&address!=spAt+1&&address!=fpAt&&address!=fpAt+1)writes.push_back({logical[address],unsigned(value)});
  }ZeroPagePeddleMachine::write(address,value);
 }
};
int main(int argc,char**argv){if(argc!=5)return 2;Run a,b;b.current=true;std::ifstream plan(argv[3]);if(!a.load(argv[1],plan)||!b.load(argv[2],plan))return 3;std::ifstream cases(argv[4]);unsigned n;if(!(cases>>n))return 4;unsigned maxA=0,maxB=0;uint64_t pairs=0,regressions=0,writeA=0,writeB=0;int64_t worst=0;std::ofstream details(std::string(argv[4])+".jsonl");
 for(unsigned c=0;c<n;++c){unsigned flags,sp,k,v;std::vector<unsigned>in,out,required;if(!(cases>>flags>>sp>>k))return 4;for(unsigned i=0;i<k;++i){cases>>v;in.push_back(v);}cases>>k;for(unsigned i=0;i<k;++i){cases>>v;out.push_back(v);}cases>>k;for(unsigned i=0;i<k;++i){cases>>v;required.push_back(v);}
  bool x=a.run(in,out,required,flags,sp),y=b.run(in,out,required,flags,sp);if(!x||!y||a.outputs!=b.outputs||a.cpu()!=b.cpu()||a.trace!=b.trace||a.writes!=b.writes){std::fprintf(stderr,"case=%u status=%u SP=%u valid=%u/%u good=%u/%u pc=%04x/%04x trace=%zu/%zu CPU=%u traceeq=%u\n",c,flags,sp,a.valid,b.valid,x,y,a.reg.pc,b.reg.pc,a.trace.size(),b.trace.size(),a.cpu()==b.cpu(),a.trace==b.trace);for(unsigned j=0;j<std::min(a.trace.size(),b.trace.size());++j)if(a.trace[j]!=b.trace[j]){std::fprintf(stderr,"trace mismatch %u: %llu/%llu\n",j,(unsigned long long)a.trace[j],(unsigned long long)b.trace[j]);break;}return 5;}
  int64_t delta=int64_t(b.clock)-int64_t(a.clock);regressions+=delta>0;worst=std::max(worst,delta);writeA+=a.writes.size();writeB+=b.writes.size();details<<"{\"case\":"<<c<<",\"before\":"<<a.clock<<",\"after\":"<<b.clock<<",\"delta\":"<<delta<<"}\n"; maxA=std::max(maxA,a.peak);maxB=std::max(maxB,b.peak);++pairs;
 }
 std::printf("{\"regressions\":%llu,\"worst_positive_delta\":%lld,\"ordinary_write_events\":[%llu,%llu],\"status\":\"green\",\"pairs\":%llu,\"cycles\":[%llu,%llu],\"source_boundaries\":[%llu,%llu],\"full_stack_parameter_bytes\":[%llu,%llu],\"real_jsrs\":[%llu,%llu],\"park_state_checks\":[%llu,%llu],\"physical_sp_stores\":[%llu,%llu],\"hardware_peak\":[%u,%u]}\n",(unsigned long long)regressions,(long long)worst,(unsigned long long)writeA,(unsigned long long)writeB,(unsigned long long)pairs,(unsigned long long)a.cycles,(unsigned long long)b.cycles,(unsigned long long)a.boundaries,(unsigned long long)b.boundaries,(unsigned long long)a.parameterBytes,(unsigned long long)b.parameterBytes,(unsigned long long)a.calls,(unsigned long long)b.calls,(unsigned long long)a.parkChecks,(unsigned long long)b.parkChecks,(unsigned long long)a.spWrites,(unsigned long long)b.spWrites,maxA,maxB);
}
