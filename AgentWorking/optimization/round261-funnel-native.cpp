#include "zeropage_peddle.cpp"
#include <array>
#include <fstream>
#include <vector>
#include <cstdio>
struct Event{unsigned at,value;bool operator==(const Event&)const=default;};
struct Fn{unsigned first,end;std::vector<unsigned>params;};
struct Cut{unsigned id,exit;uint64_t cpu;std::vector<unsigned>params;bool operator==(const Cut&)const=default;};
struct Packet{uint64_t cpu;unsigned math,shift;std::array<unsigned char,256>hardware;bool operator==(const Packet&)const=default;};
class Run:public ZeroPagePeddleMachine{
public:
 std::array<unsigned char,65536>initial{};std::array<bool,65536>code{};std::array<unsigned,2>starts{},ends{};std::array<Fn,3>functions;std::vector<Event>writes;std::vector<Cut>cuts;std::vector<Packet>packets;unsigned math=0,shift=0,pc=0,op=0,sp=0,priorA=0,hw=0;bool valid=true,audit=false;uint64_t realCalls=0,returnBytes=0;unsigned peak=0;
 struct Return{unsigned pc,sp;};std::vector<Return>returns;
 unsigned word(unsigned at)const{return memory[at]|(unsigned(memory[(at+1)&65535])<<8);}
 unsigned stack(unsigned at)const{return memory[0x100+((at+1)&255)]|(unsigned(memory[0x100+((at+2)&255)])<<8);}
 uint64_t cpu()const{return unsigned(reg.a)|(uint64_t(reg.x)<<8)|(uint64_t(reg.y)<<16)|(uint64_t(getP())<<24)|(uint64_t(reg.sp)<<32);}
 bool load(const char*path){std::ifstream f(path,std::ios::binary);std::vector<unsigned char>b((std::istreambuf_iterator<char>(f)),{});if(b.size()<3)return false;unsigned at=b[0]|(unsigned(b[1])<<8);if(at+b.size()-2>65536)return false;for(unsigned i=2;i<b.size();++i)initial[at+i-2]=b[i];initial[0]=0x2f;initial[1]=0x37;return true;}
 void cut(unsigned id,bool exit){Cut c{id,unsigned(exit),cpu(),{}};for(unsigned p:functions[id].params){c.params.push_back(memory[p]);c.params.push_back(memory[p+1]);}cuts.push_back(c);}
 bool run(unsigned id,const std::vector<unsigned>&args,unsigned flags,unsigned initialSp){
  audit=false;std::memcpy(memory,initial.data(),65536);resetCpu();clock=0;valid=true;writes.clear();cuts.clear();packets.clear();returns.clear();peak=0;const Fn&f=functions[id];if(args.size()!=f.params.size())return false;
  for(unsigned i=0;i<args.size();++i){memory[f.params[i]]=args[i];memory[f.params[i]+1]=args[i]>>8;}
  memory[0x200]=0x20;memory[0x201]=f.first;memory[0x202]=f.first>>8;memory[0x203]=0x60;memory[0x100+((initialSp+1)&255)]=0xff;memory[0x100+((initialSp+2)&255)]=0xcd;
  reg.a=flags^0x56;reg.x=0x9b;reg.y=flags^0xa7;setP(flags);reg.sp=initialSp;setPc(0x200);returns.push_back({0xcdff,(initialSp+2)&255});
  for(unsigned steps=0;steps<100000&&reg.pc!=0xce00&&valid;++steps){pc=reg.pc;if(pc!=0x200&&pc!=0x203&&!code[pc])return false;op=memory[pc];sp=reg.sp;priorA=reg.a;hw=0;
   for(unsigned i=0;i<functions.size();++i){if(pc==functions[i].first)cut(i,false);if(op==0x60&&pc>=functions[i].first&&pc<functions[i].end)cut(i,true);}
   for(unsigned end:{starts[0],starts[1],ends[0],ends[1]})if(pc==end){Packet p{cpu(),word(math),word(shift),{}};std::memcpy(p.hardware.data(),memory+0x100,256);packets.push_back(p);}
   if(op==0x20){unsigned target=word(pc+1);bool known=false;for(const Fn&fn:functions)if(fn.first==target)known=true;if(!known)return false;returns.push_back({pc+2,sp});++realCalls;}
   if(op==0x60&&(returns.empty()||stack(sp)!=returns.back().pc))return false;
   if(op==0||op==0x40)return false;unsigned popped=memory[0x100+((sp+1)&255)];audit=true;stepInstruction();audit=false;if(reg.pc!=0xce00)peak=std::max(peak,(initialSp-unsigned(reg.sp))&255);
   if(op==0x20&&(hw!=2||reg.sp!=((sp-2)&255)||stack(reg.sp)!=pc+2))return false;
   if(op==0x48&&(hw!=1||reg.sp!=((sp-1)&255)))return false;
   if(op==0x68&&(reg.a!=popped||reg.sp!=((sp+1)&255)))return false;
   if(op==0x60){auto r=returns.back();if(reg.pc!=r.pc+1||reg.sp!=r.sp)return false;returns.pop_back();}
  }
  return valid&&reg.pc==0xce00&&reg.sp==((initialSp+2)&255)&&returns.empty()&&packets.size()==2*((flags&8)?10:16);
 }
protected:
 void write(peddle::u16 at,peddle::u8 value)override{
  if(audit){if(code[at])valid=false;
   if(at>=0x100&&at<0x200){if(op==0x20){unsigned byte=hw==0?1:0;if(hw>=2||at!=0x100+((sp-hw)&255)||value!=(((pc+2)>>(8*byte))&255))valid=false;++returnBytes;}else if(op==0x48){if(hw||at!=0x100+sp||value!=priorA)valid=false;}else valid=false;++hw;}
   else writes.push_back({unsigned(at),unsigned(value)});
  }ZeroPagePeddleMachine::write(at,value);
 }
};
int main(int argc,char**argv){if(argc!=5)return 2;Run a,b;if(!a.load(argv[1])||!b.load(argv[2]))return 3;std::ifstream plan(argv[3]);unsigned n;if(!(plan>>n))return 4;for(unsigned i=0;i<n;++i){unsigned lo,hi;if(!(plan>>lo>>hi)||hi>65536)return 4;for(unsigned p=lo;p<hi;++p)a.code[p]=b.code[p]=true;}
 for(unsigned i=0;i<3;++i){Fn f;if(!(plan>>f.first>>f.end>>n))return 4;for(unsigned j=0;j<n;++j){unsigned p;if(!(plan>>p))return 4;f.params.push_back(p);}a.functions[i]=b.functions[i]=f;}
 for(unsigned i=0;i<2;++i){unsigned lo,hi;if(!(plan>>lo>>hi))return 4;a.starts[i]=b.starts[i]=lo;a.ends[i]=b.ends[i]=hi;}
 if(!(plan>>a.math>>a.shift))return 4;b.math=a.math;b.shift=a.shift;uint64_t pairs=0,old=0,newer=0,oracles=0,packetCuts=0,sourceCuts=0,parameterBytes=0;unsigned peakA=0,peakB=0;std::array<uint64_t,2>counts{},cyclesA{},cyclesB{};
 auto check=[&](unsigned id,const std::vector<unsigned>&args,unsigned bits,unsigned sp){unsigned flags=0x20|(bits&15)|((bits&16)<<2)|((bits&32)<<2);bool x=a.run(id,args,flags,sp),y=b.run(id,args,flags,sp);bool data=true;for(unsigned i=0;i<65536;++i)if(!a.code[i]&&a.memory[i]!=b.memory[i]){data=false;break;}
  bool oracle=true;
  if(!(flags&8)){
   if(id==0){unsigned expected=args[1]?args[0]/args[1]:65535;oracle=(unsigned(a.reg.a)|(unsigned(a.reg.x)<<8))==expected;++oracles;}
   else{uint64_t raw=(uint64_t(args[0])<<16)|args[1];int64_t signedValue=(raw&0x80000000u)?int64_t(raw)-0x100000000LL:int64_t(raw);uint64_t magnitude=signedValue<0?-signedValue:signedValue;unsigned count=args[2];
    if(count&&count<=32768&&(magnitude>>16)<count){uint64_t q=magnitude/count;unsigned expected=signedValue<0?unsigned(-q)&65535:unsigned(q);oracle=(unsigned(a.reg.a)|(unsigned(a.reg.x)<<8))==expected&&a.word(0xc188)==magnitude%count;++oracles;}
   }
  }
  bool same=oracle&&x&&y&&a.cpu()==b.cpu()&&a.reg.pc==b.reg.pc&&a.cuts==b.cuts&&a.writes==b.writes&&a.packets==b.packets&&data&&b.peak<=a.peak&&b.clock<a.clock;
  if(!same){std::fprintf(stderr,"bad pair%llu fn%u valid%u/%u CPU%u cuts%u writes%u packets%u data%u clock%llu/%llu peak%u/%u\n",(unsigned long long)pairs,id,x,y,a.cpu()==b.cpu(),a.cuts==b.cuts,a.writes==b.writes,a.packets==b.packets,data,(unsigned long long)a.clock,(unsigned long long)b.clock,a.peak,b.peak);return false;}
  packetCuts+=a.packets.size();sourceCuts+=a.cuts.size();for(const auto&c:a.cuts)parameterBytes+=c.params.size();
  ++pairs;++counts[id];old+=a.clock;newer+=b.clock;cyclesA[id]+=a.clock;cyclesB[id]+=b.clock;peakA=std::max(peakA,a.peak);peakB=std::max(peakB,b.peak);return true;};
 constexpr unsigned ds[]={0,1,2,3,7,255,256,257,32767,32768,65535};
 for(unsigned value=0;value<65536;value+=127)for(unsigned d:ds)if(!check(0,{value,d},(value^d)&55,(value&1)?249:127))return 5;
 for(unsigned h:{0u,1u,2u,32767u,32768u,65533u,65534u,65535u})for(unsigned low:{0u,1u,2u,127u,128u,255u,256u,257u,32767u,32768u,65533u,65534u,65535u})for(unsigned d:ds)if(!check(1,{h,low,d},(low^d)&55,(h&1)?249:127))return 5;
 for(unsigned id=0;id<2;++id)for(unsigned bits=0;bits<64;++bits)for(unsigned sp:{0u,127u,249u,253u})if(!check(id,id==0?std::vector<unsigned>{65535,257}:std::vector<unsigned>{65535,32768,257},bits,sp))return 5;
 std::fprintf(stderr,"Independent source result oracles=%llu; actual packet pre/post cuts perphase=%llu sourcecuts=%llu fullformalbytes=%llu\n",(unsigned long long)oracles,(unsigned long long)packetCuts,(unsigned long long)sourceCuts,(unsigned long long)parameterBytes);
 std::printf("{\"status\":\"green\",\"pairs\":%llu,\"cycles\":[%llu,%llu],\"hardware_peak\":[%u,%u],\"functions\":[{\"pairs\":%llu,\"cycles\":[%llu,%llu]},{\"pairs\":%llu,\"cycles\":[%llu,%llu]}],\"real_jsrs\":[%llu,%llu],\"own_return_bytes\":[%llu,%llu]}\n",(unsigned long long)pairs,(unsigned long long)old,(unsigned long long)newer,peakA,peakB,(unsigned long long)counts[0],(unsigned long long)cyclesA[0],(unsigned long long)cyclesB[0],(unsigned long long)counts[1],(unsigned long long)cyclesA[1],(unsigned long long)cyclesB[1],(unsigned long long)a.realCalls,(unsigned long long)b.realCalls,(unsigned long long)a.returnBytes,(unsigned long long)b.returnBytes);
}
