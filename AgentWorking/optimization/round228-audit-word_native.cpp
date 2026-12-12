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

unsigned status(unsigned b){return 0x20|(b&15)|((b&16)<<2)|((b&32)<<2);}
int main(int argc,char**argv){if(argc!=6)return 2;Probe a,b;if(!a.load(argv[1])||!b.load(argv[2]))return 3;Function f;f.entry=std::stoul(argv[3]);f.params.push_back({std::stoul(argv[4]),2});unsigned end=std::stoul(argv[5]);for(unsigned p=f.entry;p<end;++p)a.code[p]=b.code[p]=true;std::array<unsigned char,9>board{};uint64_t pairs=0,cyclesA=0,cyclesB=0;for(unsigned v=0;v<65536;++v)for(unsigned context=0;context<64;++context){unsigned p=status(context),sp=context&1?127:241;if(!a.run(f,{v},board,p,sp)||!b.run(f,{v},board,p,sp))return 4;if(a.reg.a!=b.reg.a||a.reg.x!=b.reg.x||a.reg.y!=b.reg.y||a.reg.sp!=b.reg.sp||a.getP()!=b.getP()||a.peak!=b.peak||a.writes!=b.writes||a.ioReads!=b.ioReads||b.clock>a.clock)return 5;if((p&8)==0&&unsigned(a.reg.a|unsigned(a.reg.x)<<8)!=((v+7)&65535))return 6;cyclesA+=a.clock;cyclesB+=b.clock;++pairs;}std::printf("{\"status\":\"green\",\"pairs\":%llu,\"before_cycles\":%llu,\"after_cycles\":%llu,\"all_AXYP_SP_HW_write_journals_exact\":true}\n",(unsigned long long)pairs,(unsigned long long)cyclesA,(unsigned long long)cyclesB);}
