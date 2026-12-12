#include "zeropage_peddle.cpp"
#include <array>
#include <fstream>
#include <iterator>
#include <cstdio>
#include <vector>
struct Event {unsigned address,value;bool operator==(const Event&)const=default;};
struct Function {unsigned entry=0;std::vector<std::pair<unsigned,unsigned>>params;};
class Probe:public ZeroPagePeddleMachine {
public:
 std::vector<unsigned char>image;std::array<bool,65536>code{};std::vector<Event>writes,ioReads;bool audit=false,valid=true;unsigned origin=0,limit=0,peak=0;uint64_t totalCycles=0;unsigned cases=0;
 bool load(const char*file){std::ifstream in(file,std::ios::binary);std::vector<unsigned char>b{std::istreambuf_iterator<char>(in),{}};if(b.size()<3)return false;origin=b[0]|unsigned(b[1])<<8;image.assign(b.begin()+2,b.end());limit=origin+image.size();return origin==0x801&&limit<0x3000;}
 bool run(const Function&f,const std::vector<unsigned>&args,const std::array<unsigned char,9>&board,unsigned flags,unsigned sp,bool main=false){
  audit=false;for(unsigned i=0;i<65536;++i)memory[i]=(i*29)^(i>>8)^0x73;std::memcpy(memory+origin,image.data(),image.size());resetCpu();clock=0;memory[0]=0x2f;memory[1]=0x37;
  for(unsigned i=0;i<9;++i)memory[0x4000+i]=board[i];
  if(args.size()!=f.params.size())return false;for(unsigned i=0;i<args.size();++i){auto [addr,width]=f.params[i];for(unsigned j=0;j<width;++j)memory[addr+j]=args[i]>>(8*j);}
  memory[0x3000]=0x20;memory[0x3001]=f.entry;memory[0x3002]=f.entry>>8;memory[0x3003]=0x60;memory[0x100+sp+1]=255;memory[0x100+sp+2]=0xcd;reg.a=flags^0x56;reg.x=0x9b;reg.y=flags^0xa7;setP(flags);reg.sp=sp;setPc(0x3000);writes.clear();ioReads.clear();valid=true;peak=0;std::vector<unsigned>returns{0xcdff};
  for(unsigned step=0;step<200000&&reg.pc!=0xce00&&!(main&&reg.pc==0xffe4)&&valid;++step){
   if(reg.pc!=0x3000&&reg.pc!=0x3003&&(reg.pc<origin||reg.pc>=limit||!code[reg.pc]))return false;
   unsigned pc=reg.pc,op=memory[pc],prior=reg.sp;if(op==0x20)returns.push_back(pc+2);if(op==0x60){if(returns.empty()||unsigned(memory[0x101+reg.sp]|unsigned(memory[0x102+reg.sp])<<8)!=returns.back())return false;returns.pop_back();}
   audit=true;stepInstruction();audit=false;if(reg.pc!=0xce00)peak=std::max(peak,(sp-unsigned(reg.sp))&255);
   if(op==0x20&&(reg.sp!=((prior-2)&255)||unsigned(memory[0x101+reg.sp]|unsigned(memory[0x102+reg.sp])<<8)!=pc+2))return false;
   if(op==0x60&&reg.sp!=((prior+2)&255))return false;
  }
  if(!valid)return false;if(main){if(reg.pc!=0xffe4||returns.empty())return false;}else if(reg.pc!=0xce00||reg.sp!=sp+2||!returns.empty())return false;
  if(!main)for(unsigned i=0;i<9;++i)if(memory[0x4000+i]!=board[i])return false;
  ++cases;totalCycles+=clock;return true;
 }
protected:
 peddle::u8 read(peddle::u16 addr)override{auto value=ZeroPagePeddleMachine::read(addr);if(audit&&addr>=0xd000)ioReads.push_back({addr,value});return value;}
 void write(peddle::u16 addr,peddle::u8 value)override{if(audit){if(code[addr])valid=false;writes.push_back({addr,value});}ZeroPagePeddleMachine::write(addr,value);}
};
unsigned status(unsigned bits){return 0x20|(bits&15)|((bits&16)<<2)|((bits&32)<<2);}
int main(int argc,char**argv){if(argc!=4)return 2;Probe a,b;if(!a.load(argv[1])||!b.load(argv[2]))return 3;std::ifstream plan(argv[3]);unsigned count;if(!(plan>>count))return 4;for(unsigned i=0;i<count;++i){unsigned lo,hi;if(!(plan>>lo>>hi))return 4;for(unsigned p=lo;p<hi;++p)a.code[p]=b.code[p]=true;}std::array<Function,6>f;for(auto&x:f){unsigned n;if(!(plan>>x.entry>>n))return 4;for(unsigned i=0;i<n;++i){unsigned p,w;if(!(plan>>p>>w))return 4;x.params.push_back({p,w});}}
 std::array<unsigned char,9>board{};uint64_t pairs=0,leafBefore=0,leafAfter=0,mainBefore=0,mainAfter=0;unsigned regressions=0,mainCases=0;
 auto compare=[&](unsigned index,std::vector<unsigned>args,unsigned context,bool main=false){unsigned p=status(context&63),sp=(context&1)?127:241;if(!a.run(f[index],args,board,p,sp,main)||!b.run(f[index],args,board,p,sp,main)){std::fprintf(stderr,"execution failed fn=%u case=%llu p=%u\n",index,(unsigned long long)pairs,p);return false;}if(a.reg.a!=b.reg.a||a.reg.x!=b.reg.x||a.reg.y!=b.reg.y||a.reg.sp!=b.reg.sp||a.getP()!=b.getP()||a.reg.pc!=b.reg.pc||a.peak!=b.peak||a.writes!=b.writes||a.ioReads!=b.ioReads){std::fprintf(stderr,"equivalence failed fn=%u case=%llu p=%u\n",index,(unsigned long long)pairs,p);return false;}if(!main&&!a.ioReads.empty())return false;if(main){++mainCases;mainBefore+=a.clock;mainAfter+=b.clock;}else{leafBefore+=a.clock;leafAfter+=b.clock;}regressions+=b.clock>a.clock;++pairs;return true;};
 constexpr unsigned edges[]={0,1,2,3,7,8,15,16,127,128,255,256,32767,32768,65534,65535};
 constexpr unsigned pixels[]={0,1,2,3,4,5,6,7,8,9,10,63,127,128,253,254,255};
 for(unsigned base=0;base<65536;++base)for(unsigned pixel:pixels)if(!compare(0,{base,pixel},base+pixel))return 5;
 for(unsigned base:edges)for(unsigned pixel=0;pixel<256;++pixel)for(unsigned context=0;context<64;++context)if(!compare(0,{base,pixel},context))return 5;
 for(unsigned cell=0;cell<256;++cell)for(unsigned selected=0;selected<2;++selected)for(unsigned pixel=0;pixel<256;++pixel)if(!compare(1,{cell,selected,pixel},cell+selected+pixel))return 5;
 for(unsigned cell=0;cell<256;++cell)for(unsigned selected=0;selected<256;++selected)if(!compare(2,{cell,selected},cell+selected))return 5;
 for(unsigned cursor=0;cursor<256;++cursor)for(unsigned key=0;key<256;++key)if(!compare(3,{cursor,key},cursor+key))return 5;
 for(unsigned pattern=0;pattern<19683;++pattern){unsigned n=pattern;for(auto&v:board){v=n%3;n/=3;}if(!compare(4,{0x4000},pattern))return 5;}
 for(unsigned value=0;value<256;++value){board.fill(value);if(!compare(4,{0x4000},value))return 5;}
 for(unsigned context=0;context<64;++context)if((context&8)==0&&!compare(5,{},context,true))return 5;
 std::printf("{\"status\":\"green\",\"pairs\":%llu,\"leaf_cycles_before\":%llu,\"leaf_cycles_after\":%llu,\"main_startup_cases\":%u,\"main_startup_cycles_before\":%llu,\"main_startup_cycles_after\":%llu,\"regressions\":%u,\"all_registers_flags_return_sp_peak_ordered_writes_io_reads_equal\":true}\n",(unsigned long long)pairs,(unsigned long long)leafBefore,(unsigned long long)leafAfter,mainCases,(unsigned long long)mainBefore,(unsigned long long)mainAfter,regressions);
}
