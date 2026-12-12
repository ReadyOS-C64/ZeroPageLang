#include "zeropage_peddle.cpp"
#include <array>
#include <cstdio>
#include <fstream>
#include <iterator>
#include <map>
#include <vector>
struct Kernel{unsigned entry,end,count,seed,index,total,term,frame,factor,bias;};
struct Output{unsigned address,value;bool operator==(const Output&)const=default;};
class Source:public ZeroPagePeddleMachine{
public:
 unsigned entry=0,fpAt=0,spAt=0,base=0,capacity=0,origin=0,end=0,active=3,frame=0,entries=0,exits=0,op=0,pc=0,oldSp=0,oldA=0,hwWrites=0,gSeed=0,gCount=0,peak=0,termWrites=0,virtuals=0;
 std::array<uint64_t,3>body_start{},body_cycles{};uint64_t parameterBytes=0,cycles=0,publications=0,realCalls=0;bool auditing=false,valid=true,current=true,closed=false;std::array<Kernel,3>kernels{};std::array<bool,65536>allowed{},code{};std::array<unsigned char,65536>initial{};std::array<bool,4>inputs{};std::vector<Output>outputs;std::vector<uint64_t>boundaries;std::map<unsigned,unsigned>markers;
 struct Ret{unsigned pc,sp;};std::vector<Ret>returns;
 unsigned word(unsigned at)const{return memory[at]|unsigned(memory[at+1])<<8;}
 uint64_t cpu()const{return unsigned(reg.a)|(uint64_t(reg.x)<<8)|(uint64_t(reg.y)<<16)|(uint64_t(getP())<<24)|(uint64_t(reg.sp)<<32);}
 unsigned oracle(unsigned i)const{unsigned s=gSeed;for(unsigned j=0;j<gCount;++j)s=(s+kernels[i].factor*j+kernels[i].bias)&65535;return s;}
 bool params(const Kernel&k){parameterBytes+=3;return memory[frame+k.count]==gCount&&word(frame+k.seed)==gSeed;}
 bool load(const char*path){std::ifstream in(path,std::ios::binary);std::vector<unsigned char>raw{std::istreambuf_iterator<char>(in),{}};if(raw.size()<3)return false;origin=raw[0]|unsigned(raw[1])<<8;end=origin+raw.size()-2;if(origin!=0x801||end>=0x3000)return false;for(unsigned a=0;a<65536;++a)initial[a]=(a*29)^(a>>8)^0x73;std::copy(raw.begin()+2,raw.end(),initial.begin()+origin);initial[0]=0x2f;initial[1]=0x37;return true;}
 bool run(unsigned seed,unsigned count,unsigned flags,unsigned sp){
  auditing=false;std::memcpy(memory,initial.data(),65536);resetCpu();clock=0;setP(flags);reg.a=(seed^count^0x59);reg.x=(seed>>8)^0xa6;reg.y=(seed*37+count)^0x37;reg.sp=sp;setPc(0x3000);memory[0x3000]=0x20;memory[0x3001]=entry;memory[0x3002]=entry>>8;memory[0x3003]=0x60;memory[0x100+sp+1]=0xff;memory[0x100+sp+2]=0xcd;memory[0xc100]=count;memory[0xc101]=0x83;memory[0xc102]=seed;memory[0xc103]=seed>>8;
  gSeed=seed;gCount=count;valid=true;active=3;entries=exits=peak=termWrites=virtuals=0;inputs.fill(false);outputs.clear();boundaries.clear();body_cycles.fill(0);returns.clear();returns.push_back({0xcdff,sp+2});
  for(unsigned steps=0;steps<1000000&&reg.pc!=0xce00&&valid;++steps){
   if(!code[reg.pc]&&reg.pc!=0x3000&&reg.pc!=0x3003)return false;peak=std::max(peak,(sp-unsigned(reg.sp))&255);
   for(unsigned i=0;i<3;++i)if(reg.pc==kernels[i].entry){if(active!=3||entries>=6||i!=entries%3)return false;frame=word(fpAt);const auto&k=kernels[i];if(frame<base||frame+k.frame>base+capacity||word(spAt)!=frame+k.frame||!params(k))return false;active=i;body_start[i]=clock;termWrites=virtuals=0;boundaries.push_back(cpu());++entries;}
   if(auto it=markers.find(reg.pc);it!=markers.end()){
    if(active!=2||virtuals%9!=it->second)return false;unsigned i=word(frame+kernels[2].index),expected=(i<<it->second)&65535;if(i>=count||(unsigned(reg.a)|(unsigned(reg.x)<<8))!=expected)return false;++virtuals;++publications;
   }
   pc=reg.pc;op=memory[pc];oldSp=reg.sp;oldA=reg.a;hwWrites=0;unsigned returning=3;
   if(op==0x20){unsigned target=word(pc+1);if(!code[target])return false;returns.push_back({pc+2,oldSp});++realCalls;}
   if(op==0x60){if(returns.empty()||word(0x100+oldSp+1)!=returns.back().pc)return false;if(active<3){const auto&k=kernels[active];if(pc<k.entry||pc>=k.end||!params(k)||(unsigned(reg.a)|(unsigned(reg.x)<<8))!=oracle(active)||word(frame+k.index)!=count||word(frame+k.total)!=oracle(active)||word(fpAt)!=frame||word(spAt)!=frame+k.frame)return false;if(active==2&&((closed&&(virtuals||termWrites))||(!closed&&(virtuals!=9*count||termWrites))))return false;boundaries.push_back(cpu());returning=active;++exits;active=3;}}
   if(op==0)return false;unsigned popped=memory[0x100+oldSp+1];auditing=true;stepInstruction();auditing=false;
   if(op==0x20&&(hwWrites!=2||reg.sp!=((oldSp-2)&255)||word(0x100+reg.sp+1)!=pc+2))return false;
   if(op==0x48&&(hwWrites!=1||reg.sp!=((oldSp-1)&255)))return false;
   if(op==0x68&&(reg.a!=popped||reg.sp!=((oldSp+1)&255)))return false;
   if(op==0x60){const auto r=returns.back();if(reg.pc!=r.pc+1||reg.sp!=r.sp)return false;returns.pop_back();if(returning<3)body_cycles[returning]+=clock-body_start[returning];}
  }
  if(!valid||reg.pc!=0xce00||reg.sp!=sp+2||!returns.empty()||active!=3||entries!=6||exits!=6||outputs.size()!=12||!inputs[0]||!inputs[2]||!inputs[3]||memory[0xc100]!=count||memory[0xc101]!=0x83||word(0xc102)!=seed||word(fpAt)!=base||word(spAt)!=base)return false;
  for(unsigned i=0;i<12;++i){unsigned part=i%6,k=part/2,byte=part%2;if(outputs[i].address!=0xc110+part||outputs[i].value!=((oracle(k)>>(8*byte))&255))return false;}
  for(unsigned p=sp+1;p<256;++p){unsigned expected=p==sp+1?0xff:p==sp+2?0xcd:initial[0x100+p];if(memory[0x100+p]!=expected)return false;}
  if(memory[base-1]!=initial[base-1]||memory[base+capacity]!=initial[base+capacity])return false;cycles+=clock;return true;
 }
protected:
 peddle::u8 read(peddle::u16 address)override{if(auditing){if(address>=0xd000)valid=false;if(address>=0xc100&&address<0xc104)inputs[address-0xc100]=true;}return ZeroPagePeddleMachine::read(address);}
 void write(peddle::u16 address,peddle::u8 value)override{
  if(auditing){if(address>=0x100&&address<0x200){if(op==0x20){unsigned byte=hwWrites==0?1:0;if(hwWrites>=2||address!=0x100+((oldSp-hwWrites)&255)||value!=(((pc+2)>>(8*byte))&255))valid=false;}else if(op==0x48){if(address!=0x100+oldSp||value!=oldA||hwWrites)valid=false;}else valid=false;++hwWrites;}
   else if(address>=0xc110&&address<0xc116)outputs.push_back({unsigned(address),unsigned(value)});
   else if(!allowed[address])valid=false;
   if(address>=base&&address<base+capacity&&active<3&&(address<frame||address>=frame+kernels[active].frame))valid=false;
   if(active==2&&(address==frame+kernels[2].term||address==frame+kernels[2].term+1)){
    unsigned byte=address-frame-kernels[2].term,stage=(termWrites/2)%9,i=word(frame+kernels[2].index),expected=(i<<stage)&65535;
    if(current||byte!=termWrites%2||value!=((expected>>(8*byte))&255)||i>=gCount)valid=false;++termWrites;
   }
  }ZeroPagePeddleMachine::write(address,value);
 }
};
unsigned status(unsigned bits){return 0x20|(bits&7)|((bits&8)<<3)|((bits&16)<<3);}
int main(int argc,char**argv){if(argc<4||argc>5)return 2;Source a,b;b.closed=true;if(!a.load(argv[1])||!b.load(argv[2]))return 3;std::ifstream plan(argv[3]);for(auto*m:{&a,&b}){if(!(plan>>m->entry>>m->fpAt>>m->spAt>>m->base>>m->capacity))return 4;for(auto&k:m->kernels)if(!(plan>>k.entry>>k.end>>k.count>>k.seed>>k.index>>k.total>>k.term>>k.frame>>k.factor>>k.bias))return 4;for(unsigned pass=0;pass<2;++pass){unsigned n;if(!(plan>>n))return 4;for(unsigned i=0;i<n;++i){unsigned first,last;if(!(plan>>first>>last)||first>last||last>65536)return 4;for(unsigned p=first;p<last;++p)(pass?m->code:m->allowed)[p]=true;}}unsigned n;if(!(plan>>n))return 4;for(unsigned i=0;i<n;++i){unsigned pc,stage;if(!(plan>>pc>>stage)||stage>8)return 4;m->markers[pc]=stage;}}
 std::array<bool,256>seen{};std::array<std::array<uint64_t,3>,256>costA{},costB{};std::array<uint64_t,3>regressions{};std::array<int64_t,3>worst{};uint64_t pairs=0;unsigned maxPeakA=0,maxPeakB=0;auto run=[&](unsigned seed,unsigned count,unsigned flags){constexpr unsigned sps[]={16,127,241,247};unsigned sp=sps[pairs&3];if(!a.run(seed,count,flags,sp)||!b.run(seed,count,flags,sp)||a.outputs!=b.outputs){std::fprintf(stderr,"native source/typed parameters/own calls failure seed=%u count=%u valid=%u/%u entries=%u/%u exits=%u/%u\n",seed,count,a.valid,b.valid,a.entries,b.entries,a.exits,b.exits);return false;}if(a.cpu()!=b.cpu()||a.boundaries!=b.boundaries){std::fprintf(stderr,"raw fullprogram/entry/return CPU mismatch seed=%u count=%u final=%u boundaries=%u\n",seed,count,a.cpu()==b.cpu(),a.boundaries==b.boundaries);return false;}for(unsigned i=0;i<3;++i){if(a.body_cycles[i]%2||b.body_cycles[i]%2)return false;auto x=a.body_cycles[i]/2,y=b.body_cycles[i]/2;if(seen[count]&&(costA[count][i]!=x||costB[count][i]!=y)){std::fprintf(stderr,"unexpected data-dependent body timing\n");return false;}costA[count][i]=x;costB[count][i]=y;int64_t d=int64_t(y)-int64_t(x);if(d>0){++regressions[i];worst[i]=std::max(worst[i],d);}}seen[count]=true;maxPeakA=std::max(maxPeakA,a.peak);maxPeakB=std::max(maxPeakB,b.peak);++pairs;return true;};
 for(unsigned seed=0;seed<65536;++seed)if(!run(seed,1,status((seed^(seed>>8))&31)))return 5;
 constexpr unsigned seeds[]={0,1,127,128,255,256,257,32767,32768,33023,33024,33025,65279,65280,65534,65535},counts[]={0,1,2,3,7,15,127,254,255};
 for(unsigned seed:seeds)for(unsigned count=0;count<256;++count)if(!run(seed,count,status((seed^count)&31)))return 5;
 for(unsigned seed:seeds)for(unsigned count:counts)for(unsigned bits=0;bits<32;++bits)if(!run(seed,count,status(bits)))return 5;
 if(argc==5){std::ofstream out(argv[4]);out<<"{\"method\":\"Actual source helper entry through RTS body cycles, caller JSR excluded; each of two physical calls equal, all sampled word values/status/SP contexts agree per count. Not an independent synthetic helper.\",\"rows\":[";for(unsigned n=0;n<256;++n){if(!seen[n])return 6;if(n)out<<",";out<<"{\"count\":"<<n<<",\"before\":[";for(unsigned i=0;i<3;++i){if(i)out<<",";out<<costA[n][i];}out<<"],\"after\":[";for(unsigned i=0;i<3;++i){if(i)out<<",";out<<costB[n][i];}out<<"]}";}out<<"],\"regression_cases\":["<<regressions[0]<<","<<regressions[1]<<","<<regressions[2]<<"],\"worst_positive_delta\":["<<worst[0]<<","<<worst[1]<<","<<worst[2]<<"]}\n";}
 std::printf("{\"status\":\"green\",\"pairs\":%llu,\"physical_helper_calls_per_phase\":%llu,\"full_parameter_bytes_per_phase\":[%llu,%llu],\"source_word_register_publications\":[%llu,%llu],\"whole_program_hw_peak\":[%u,%u],\"actual_cycles\":[%llu,%llu]}\n",(unsigned long long)pairs,(unsigned long long)pairs*6,(unsigned long long)a.parameterBytes,(unsigned long long)b.parameterBytes,(unsigned long long)a.publications,(unsigned long long)b.publications,maxPeakA,maxPeakB,(unsigned long long)a.cycles,(unsigned long long)b.cycles);
}
