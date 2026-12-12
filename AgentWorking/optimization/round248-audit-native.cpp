#include "zeropage_peddle.cpp"
#include <array>
#include <fstream>
#include <iterator>
#include <map>
#include <vector>
#include <cstdio>
struct Param {unsigned at,width;};
struct Fn {unsigned id,first,last,stacked,size,offset;std::vector<Param>params;};
struct Output {unsigned at,value;bool operator==(const Output&)const=default;};
struct Boundary {
 unsigned fn,inv,exit,fp,sp;uint64_t cpu;std::vector<unsigned>params;bool selected;
 unsigned iteration;
 bool operator==(const Boundary&)const=default;
};
struct Invocation {unsigned count=0,d=0,entries=0,returns=0;bool seen=false;};
class Run:public ZeroPagePeddleMachine {
public:
 unsigned entry,base,capacity,fpAt,spAt,rootId,helperId,countAt,bodyAt,origin,limit;
 unsigned pc,op,oldSp,oldA,oldP,hwWrites,peak,activeInv=0;
 bool audit=false,valid=true;
 std::array<unsigned char,65536>initial{};
 std::array<bool,65536>allowed{},code{};
 std::array<unsigned,65536>logical{};
 std::array<unsigned,256>hardware{};
 std::array<bool,16>inputReads{};
 std::vector<Fn>functions;
 std::vector<Boundary>trace;
 std::vector<Invocation>invocations;
 std::vector<Output>outputs;
 std::map<unsigned,std::pair<unsigned,unsigned>>sites;
 struct Return {unsigned pc,sp,site,caller,target;};
 std::vector<Return>returns;
 uint64_t boundaries=0,paramBytes=0,calls=0,cycles=0,phpPushes=0,ownReturnBytes=0;
 unsigned word(unsigned at)const{return memory[at]|unsigned(memory[at+1])<<8;}
 unsigned stackWord(unsigned sp)const{return memory[0x100+((sp+1)&255)]|unsigned(memory[0x100+((sp+2)&255)])<<8;}
 uint64_t cpu()const{return unsigned(reg.a)|(uint64_t(reg.x)<<8)|(uint64_t(reg.y)<<16)|(uint64_t(getP())<<24)|(uint64_t(reg.sp)<<32);}
 const Fn*owner(unsigned at)const{for(const auto&f:functions)if(at>=f.first&&at<f.last)return &f;return nullptr;}
 bool boundary(const Fn&f,bool exit){
  if(f.id==rootId&&!exit){if(activeInv)return false;invocations.push_back({});activeInv=invocations.size();}
  bool top=f.id==helperId&&activeInv&&!returns.empty()&&returns.back().caller==rootId;
  bool selected=top;
  if(activeInv)for(const auto&r:returns)if(r.caller==rootId){for(const auto&one:functions)if(one.id==helperId&&r.target==one.first)selected=true;}
  unsigned iteration=selected?invocations[activeInv-1].entries+unsigned(top&&!exit):0;
  unsigned fp=capacity?word(fpAt):0,sp=capacity?word(spAt):0;
  if(!(f.first==entry&&!exit)&&f.stacked&&(fp!=base+f.offset||sp!=fp+f.size||sp>base+capacity))return false;
  Boundary b{f.id,activeInv,unsigned(exit),fp,sp,cpu(),{},selected,iteration};++boundaries;
  for(auto p:f.params)for(unsigned j=0;j<p.width;++j){b.params.push_back(memory[(f.stacked?fp:0)+p.at+j]);++paramBytes;}
  trace.push_back(std::move(b));
  if(top){auto&v=invocations[activeInv-1];if(exit)++v.returns;else ++v.entries;}
  if(f.id==rootId&&exit)activeInv=0;
  return true;
 }
 bool load(const char*path,std::istream&plan){
  std::ifstream file(path,std::ios::binary);std::vector<unsigned char>raw{std::istreambuf_iterator<char>(file),{}};
  if(raw.size()<3)return false;origin=raw[0]|unsigned(raw[1])<<8;limit=origin+raw.size()-2;if(origin!=0x801||limit>=0x3000)return false;
  for(unsigned i=0;i<65536;++i){initial[i]=(i*29)^(i>>8)^0x73;logical[i]=i;}
  std::copy(raw.begin()+2,raw.end(),initial.begin()+origin);initial[0]=0x2f;initial[1]=0x37;
  if(!(plan>>entry>>base>>capacity>>fpAt>>spAt>>rootId>>helperId>>countAt>>bodyAt))return false;
  unsigned n;if(!(plan>>n))return false;
  for(unsigned i=0;i<n;++i){Fn f;unsigned k;if(!(plan>>f.id>>f.first>>f.last>>f.stacked>>f.size>>f.offset>>k))return false;for(unsigned j=0;j<k;++j){Param p;if(!(plan>>p.at>>p.width))return false;f.params.push_back(p);}functions.push_back(f);}
  for(unsigned mode=0;mode<2;++mode){if(!(plan>>n))return false;for(unsigned i=0;i<n;++i){unsigned lo,hi;if(!(plan>>lo>>hi)||lo>hi||hi>65536)return false;for(unsigned at=lo;at<hi;++at)(mode?code:allowed)[at]=true;}}
  if(!(plan>>n))return false;for(unsigned i=0;i<n;++i){unsigned lo,hi,id;if(!(plan>>lo>>hi>>id)||lo>hi||hi>65536)return false;for(unsigned at=lo;at<hi;++at)logical[at]=0x10000000+(id<<16)+(at-lo);}
  if(!(plan>>n))return false;for(unsigned i=0;i<n;++i){unsigned pc,id,target;if(!(plan>>pc>>id>>target)||!sites.emplace(pc,std::pair{id,target}).second)return false;}
  return true;
 }
 bool run(const std::vector<unsigned>&input,const std::vector<unsigned>&expected,unsigned flags,unsigned sp){
  audit=false;std::memcpy(memory,initial.data(),65536);resetCpu();clock=0;valid=true;activeInv=0;peak=0;
  trace.clear();outputs.clear();returns.clear();invocations.clear();inputReads.fill(false);
  for(unsigned i=0;i<input.size();++i)memory[0xc100+i]=input[i];for(unsigned i=0;i<2;++i)memory[0xc110+i]=0xa5+i;
  memory[0x3000]=0x20;memory[0x3001]=entry;memory[0x3002]=entry>>8;memory[0x3003]=0x60;
  memory[0x100+sp+1]=0xff;memory[0x100+sp+2]=0xcd;for(unsigned i=0;i<256;++i)hardware[i]=memory[0x100+i];
  reg.a=0x59^input[0];reg.x=0xa6;reg.y=0x37;reg.sp=sp;setP(flags);setPc(0x3000);returns.push_back({0xcdff,sp+2,0,~0u,~0u});
  for(unsigned step=0;step<2000000&&reg.pc!=0xce00&&valid;++step){
   if(reg.pc!=0x3000&&reg.pc!=0x3003&&!code[reg.pc])return false;
   for(const auto&f:functions)if(reg.pc==f.first&&!boundary(f,false))return false;
   if(reg.pc==bodyAt&&activeInv){auto&v=invocations[activeInv-1];if(!v.seen){v.count=memory[countAt];v.d=getP()&8;v.seen=true;}}
   pc=reg.pc;op=memory[pc];oldSp=reg.sp;oldA=reg.a;oldP=getP();hwWrites=0;
   if(op==0x20){unsigned target=word(pc+1),site=0,caller=~0u;if(pc==0x3000){if(target!=entry)return false;}else{auto it=sites.find(pc);if(it==sites.end()||it->second.second!=target)return false;site=it->second.first;if(const auto*f=owner(pc))caller=f->id;}if(!code[target])return false;returns.push_back({pc+2,oldSp,site,caller,target});++calls;}
   if(op==0x60){if(returns.empty()||stackWord(oldSp)!=returns.back().pc)return false;if(const auto*f=owner(pc);f&&!boundary(*f,true))return false;}
   if(op==0||op==0x40)return false;unsigned popped=memory[0x100+((oldSp+1)&255)];audit=true;stepInstruction();audit=false;
   if(reg.pc!=0xce00)peak=std::max(peak,(sp-unsigned(reg.sp))&255);
   if(op==0x20&&(hwWrites!=2||reg.sp!=((oldSp-2)&255)||stackWord(reg.sp)!=pc+2))return false;
   if((op==0x48||op==0x08)&&(hwWrites!=1||reg.sp!=((oldSp-1)&255)))return false;
   if(op==0x68&&(reg.a!=popped||reg.sp!=((oldSp+1)&255)))return false;
   if(op==0x60){auto ret=returns.back();if(reg.pc!=ret.pc+1||reg.sp!=ret.sp)return false;returns.pop_back();}
  }
  if(!valid||reg.pc!=0xce00||reg.sp!=sp+2||!returns.empty()||activeInv||(capacity&&(word(fpAt)!=base||word(spAt)!=base))||outputs.size()!=2)return false;
  for(unsigned i=0;i<input.size();++i)if(memory[0xc100+i]!=input[i]||!inputReads[i])return false;
  for(unsigned i=0;i<2;++i){if(outputs[i].at!=0xc110+i||memory[0xc110+i]!=outputs[i].value)return false;if(!expected.empty()&&outputs[i].value!=expected[i])return false;}
  for(unsigned at=sp+1;at<256;++at){unsigned value=at==sp+1?0xff:at==sp+2?0xcd:initial[0x100+at];if(memory[0x100+at]!=value)return false;}
  if(capacity)for(unsigned at:{base-1,base+capacity})if(memory[at]!=initial[at])return false;
  for(unsigned at:{0xc0ffu,0xc100u+unsigned(input.size()),0xc10fu,0xc112u})if(memory[at]!=initial[at])return false;
  cycles+=clock;return true;
 }
 std::vector<Boundary>filtered(bool optimized)const{
  std::vector<Boundary>result;
  for(auto e:trace){if(e.selected){const auto&v=invocations[e.inv-1];if(v.seen&&!v.d&&v.count>=4){if(!optimized&&e.iteration!=v.count)continue;e.iteration=v.count;}}result.push_back(e);}return result;
 }
 bool callCounts(bool optimized)const{
  for(const auto&v:invocations){unsigned expected=optimized&&v.seen&&!v.d&&v.count>=4?1:v.count;if(v.entries!=expected||v.returns!=expected)return false;}return !invocations.empty();
 }
 std::map<unsigned,unsigned>data()const{std::map<unsigned,unsigned>result;for(unsigned at=origin;at<limit;++at)if(!code[at]&&logical[at]>=0x10000000)result.emplace(logical[at],memory[at]);return result;}
protected:
 peddle::u8 read(peddle::u16 at)override{if(audit){if(at>=0xd000)valid=false;if(at>=0xc100&&at<0xc110)inputReads[at-0xc100]=true;}return ZeroPagePeddleMachine::read(at);}
 void write(peddle::u16 at,peddle::u8 value)override{
  if(audit){if(at>=0x100&&at<0x200){unsigned normalized=value;if(op==0x20){unsigned byte=hwWrites==0?1:0;if(hwWrites>=2||at!=0x100+((oldSp-hwWrites)&255)||value!=(((pc+2)>>(8*byte))&255))valid=false;normalized=0x10000000|(returns.back().site<<9)|(oldSp<<1)|byte;++ownReturnBytes;}else if(op==0x48){if(hwWrites||at!=0x100+oldSp||value!=oldA)valid=false;}else if(op==0x08){if(hwWrites||at!=0x100+oldSp||value!=oldP)valid=false;++phpPushes;}else valid=false;hardware[at-0x100]=normalized;++hwWrites;}
   else if(at>=0xc110&&at<0xc120)outputs.push_back({unsigned(at),unsigned(value)});else if(!allowed[at])valid=false;
  }ZeroPagePeddleMachine::write(at,value);
 }
};
int main(int argc,char**argv){
 if(argc!=5)return 2;Run a,b;std::ifstream plan(argv[3]);if(!a.load(argv[1],plan)||!b.load(argv[2],plan))return 3;
 std::ifstream samples(argv[4]);unsigned n;if(!(samples>>n))return 4;std::ofstream details(std::string(argv[4])+".jsonl");
 uint64_t pairs=0,regressions=0,matched=0,active=0,decimal=0;int64_t worst=0;unsigned peakA=0,peakB=0;
 for(unsigned c=0;c<n;++c){unsigned flags,sp,k,value;std::vector<unsigned>input,expected;if(!(samples>>flags>>sp>>k))return 4;for(unsigned i=0;i<k;++i){samples>>value;input.push_back(value);}samples>>k;for(unsigned i=0;i<k;++i){samples>>value;expected.push_back(value);}
  bool x=a.run(input,expected,flags,sp),y=b.run(input,expected,flags,sp);auto left=a.filtered(false),right=b.filtered(true);
  bool equal=x&&y&&a.callCounts(false)&&b.callCounts(true)&&a.outputs==b.outputs&&a.cpu()==b.cpu()&&a.peak==b.peak&&left==right&&a.hardware==b.hardware&&a.data()==b.data();
  if(equal)for(unsigned at=0;at<65536;++at){if((at>=a.origin&&at<a.limit)||(at>=b.origin&&at<b.limit)||(at>=0x100&&at<0x200))continue;if(a.memory[at]!=b.memory[at]){equal=false;break;}}
  if(!equal){std::fprintf(stderr,"case=%u flags=%u SP=%u valid=%u/%u good=%u/%u pc=%04x/%04x counts=%u/%u CPU=%u peak=%u/%u trace=%zu/%zu equal=%u HW=%u data=%u out=%u\n",c,flags,sp,a.valid,b.valid,x,y,a.reg.pc,b.reg.pc,a.callCounts(false),b.callCounts(true),a.cpu()==b.cpu(),a.peak,b.peak,left.size(),right.size(),left==right,a.hardware==b.hardware,a.data()==b.data(),a.outputs==b.outputs);for(unsigned j=0;j<std::min(left.size(),right.size());++j)if(left[j]!=right[j]){const auto&l=left[j];const auto&r=right[j];std::fprintf(stderr,"boundary=%u fn=%u/%u inv=%u/%u exit=%u/%u cpu=%llx/%llx FP=%x/%x SP=%x/%x params=%u\n",j,l.fn,r.fn,l.inv,r.inv,l.exit,r.exit,(unsigned long long)l.cpu,(unsigned long long)r.cpu,l.fp,r.fp,l.sp,r.sp,l.params==r.params);break;}return 5;}
  matched+=left.size();for(const auto&v:a.invocations){active+=v.seen&&!v.d&&v.count>=4;decimal+=v.seen&&v.d;}
  int64_t delta=int64_t(b.clock)-int64_t(a.clock);regressions+=delta>0;worst=std::max(worst,delta);peakA=std::max(peakA,a.peak);peakB=std::max(peakB,b.peak);details<<"{\"case\":"<<c<<",\"p\":"<<flags<<",\"before\":"<<a.clock<<",\"after\":"<<b.clock<<",\"delta\":"<<delta<<"}\n";++pairs;
 }
 std::printf("{\"status\":\"green\",\"pairs\":%llu,\"cycles\":[%llu,%llu],\"regressions\":%llu,\"worst_positive_delta\":%lld,\"source_boundaries\":[%llu,%llu],\"parameter_bytes\":[%llu,%llu],\"matched_boundaries\":%llu,\"real_jsrs\":[%llu,%llu],\"active_prefix_invocations\":%llu,\"decimal_fallback_invocations\":%llu,\"php_pushes\":[%llu,%llu],\"own_return_bytes\":[%llu,%llu],\"hardware_peak\":[%u,%u]}\n",(unsigned long long)pairs,(unsigned long long)a.cycles,(unsigned long long)b.cycles,(unsigned long long)regressions,(long long)worst,(unsigned long long)a.boundaries,(unsigned long long)b.boundaries,(unsigned long long)a.paramBytes,(unsigned long long)b.paramBytes,(unsigned long long)matched,(unsigned long long)a.calls,(unsigned long long)b.calls,(unsigned long long)active,(unsigned long long)decimal,(unsigned long long)a.phpPushes,(unsigned long long)b.phpPushes,(unsigned long long)a.ownReturnBytes,(unsigned long long)b.ownReturnBytes,peakA,peakB);
}
