#include "zeropage_peddle.cpp"
#include <array>
#include <fstream>
#include <iterator>
#include <cstdio>
#include <vector>
struct Event{unsigned address,value;bool operator==(const Event&)const=default;};
struct Packet{unsigned first,end,base,index;};
struct Cut{unsigned id,exit,a,x,y,p,sp,pointer,value,base,index,pending;bool operator==(const Cut&)const=default;};
struct ABI{unsigned first,end;std::vector<std::pair<unsigned,unsigned>>params;};
struct Function{unsigned entry;std::vector<std::pair<unsigned,unsigned>>params;};
class Probe:public ZeroPagePeddleMachine{
public:
 std::vector<unsigned char>image;std::array<bool,65536>code{};std::vector<Packet>packets;std::vector<Event>writes,ioReads;std::vector<Cut>cuts;
 std::vector<ABI>functions;std::vector<uint64_t>boundaries;uint64_t sourceBoundaryCount=0,parameterBytesChecked=0;unsigned seenMask=0;
 unsigned origin=0,limit=0,pointer=0,value=0,peak=0,auditPC=0,omitted=0;bool old=false,audit=false,valid=true;
 unsigned word(unsigned at)const{return memory[at]|unsigned(memory[at+1])<<8;}
 bool load(const char*path){std::ifstream f(path,std::ios::binary);std::vector<unsigned char>b{std::istreambuf_iterator<char>(f),{}};if(b.size()<3)return false;origin=b[0]|unsigned(b[1])<<8;image.assign(b.begin()+2,b.end());limit=origin+image.size();return origin==0x801&&limit<0x3000;}
 void initialize(){audit=false;for(unsigned i=0;i<65536;++i)memory[i]=(i*29)^(i>>8)^0x73;std::memcpy(memory+origin,image.data(),image.size());resetCpu();clock=0;memory[0]=0x2f;memory[1]=0x37;writes.clear();ioReads.clear();cuts.clear();boundaries.clear();omitted=peak=0;valid=true;}
 void observe(){for(unsigned id=0;id<functions.size();++id){auto&f=functions[id];bool entry=reg.pc==f.first,exit=reg.pc>=f.first&&reg.pc<f.end&&memory[reg.pc]==0x60;if(entry||exit){++sourceBoundaryCount;seenMask|=1u<<id;boundaries.push_back(id*2+exit);boundaries.push_back(unsigned(reg.a)|(uint64_t(reg.x)<<8)|(uint64_t(reg.y)<<16)|(uint64_t(getP())<<24)|(uint64_t(reg.sp)<<32));for(auto [at,width]:f.params)for(unsigned j=0;j<width;++j){boundaries.push_back(memory[at+j]);++parameterBytesChecked;}}}for(unsigned i=0;i<packets.size();++i){auto k=packets[i];if(reg.pc==k.first||reg.pc==k.end)cuts.push_back({i,unsigned(reg.pc==k.end),reg.a,reg.x,reg.y,getP(),reg.sp,word(pointer),word(value),word(k.base),word(k.index),memory[0x100+((reg.sp+1)&255)]});}}
 bool step(){observe();auditPC=reg.pc;audit=true;stepInstruction();audit=false;return valid;}
 bool run(const Function&f,const std::vector<unsigned>&args,const std::array<unsigned char,9>&board,unsigned flags,unsigned sp,bool main=false){
  initialize();for(unsigned i=0;i<9;++i)memory[0x4000+i]=board[i];if(args.size()!=f.params.size())return false;
  for(unsigned i=0;i<args.size();++i){auto [at,width]=f.params[i];if(width==9){for(unsigned j=0;j<9;++j)memory[at+j]=board[j];}else{if(width>2)return false;for(unsigned j=0;j<width;++j)memory[at+j]=args[i]>>(8*j);}}
  memory[0x3000]=0x20;memory[0x3001]=f.entry;memory[0x3002]=f.entry>>8;memory[0x3003]=0x60;memory[0x100+sp+1]=255;memory[0x100+sp+2]=0xcd;
  reg.a=flags^0x56;reg.x=0x9b;reg.y=flags^0xa7;setP(flags);reg.sp=sp;setPc(0x3000);std::vector<unsigned>returns{0xcdff};
  for(unsigned count=0;count<200000&&reg.pc!=0xce00&&!(main&&reg.pc==0xffe4)&&valid;++count){
   unsigned pc=reg.pc,op=memory[pc],prior=reg.sp;if(pc!=0x3000&&pc!=0x3003&&(pc<origin||pc>=limit||!code[pc]))return false;
   if(op==0x20)returns.push_back(pc+2);if(op==0x60){if(returns.empty()||word(0x101+reg.sp)!=returns.back())return false;returns.pop_back();}
   if(!step())return false;if(reg.pc!=0xce00)peak=std::max(peak,(sp-unsigned(reg.sp))&255);
   if(op==0x20&&(reg.sp!=((prior-2)&255)||word(0x101+reg.sp)!=pc+2))return false;if(op==0x60&&reg.sp!=((prior+2)&255))return false;
  }
  if(main){if(reg.pc!=0xffe4||returns.empty())return false;}else if(reg.pc!=0xce00||reg.sp!=sp+2||!returns.empty())return false;
  if(!main)for(unsigned i=0;i<9;++i)if(memory[0x4000+i]!=board[i])return false;if(!main){if(f.params.size()!=2||f.params[0].second!=9)return false;for(unsigned i=0;i<9;++i)if(memory[f.params[0].first+i]!=board[i])return false;}
  if(!main){constexpr unsigned offsets[]={214,218,222,374,378,382,534,538,542};std::vector<Event>visible;for(auto e:writes)if((e.address>=0x400&&e.address<0x800)||(e.address>=0xd800&&e.address<0xdc00))visible.push_back(e);if(visible.size()!=162)return false;unsigned n=0,cursor=args[1];for(unsigned i=0;i<9;++i){unsigned cell=board[i];bool selected=i==cursor;unsigned color=selected?7:cell==1?2:cell==2?3:15;for(unsigned pixel=0;pixel<9;++pixel){unsigned offset=offsets[i]+pixel/3*40+pixel%3;bool filled=cell==0?selected:cell==1?pixel%2==0:pixel!=4;for(auto e:{Event{0x400+offset,filled?160u:32u},Event{0xd800+offset,filled?color:15u}}){if(visible[n++]!=e||memory[e.address]!=e.value)return false;}}}}return valid;
 }
 bool packet(unsigned id,unsigned base,unsigned index,unsigned flags,unsigned context){
  initialize();auto k=packets[id];memory[k.base]=base;memory[k.base+1]=base>>8;memory[k.index]=index;memory[k.index+1]=index>>8;memory[pointer]=context^0x93;memory[pointer+1]=(context>>8)^0x71;
  reg.a=context^0x56;reg.x=(context>>8)^0x9b;reg.y=context^0xa7;reg.sp=(context&1)?127:241;setP(flags);setPc(k.first);
  unsigned steps=0;while(reg.pc!=k.end&&steps<16){if(!code[reg.pc]||!step())return false;++steps;}
  observe();if(reg.pc!=k.end||steps!=(old?15u:10u)||word(value)!=index)return false;
  if(!(flags&8)&&word(pointer)!=((base+index)&65535))return false;
  return valid;
 }
protected:
 peddle::u8 read(peddle::u16 at)override{auto v=ZeroPagePeddleMachine::read(at);if(audit&&at>=0xd000)ioReads.push_back({at,v});return v;}
 void write(peddle::u16 at,peddle::u8 v)override{
  if(audit){if(code[at])valid=false;bool skip=false;if(old)for(auto k:packets)if(auditPC==k.first+6||auditPC==k.first+8){unsigned byte=auditPC==k.first+8;if(at!=pointer+byte||v!=memory[k.base+byte])valid=false;skip=true;++omitted;}
   if(!skip)writes.push_back({at,v});}
  ZeroPagePeddleMachine::write(at,v);
 }
};
unsigned status(unsigned bits){return 0x20|(bits&15)|((bits&16)<<2)|((bits&32)<<2);}
int main(int argc,char**argv){
 if(argc!=6)return 2;Probe a,b;a.old=true;if(!a.load(argv[1])||!b.load(argv[2]))return 3;std::ifstream plan(argv[3]);unsigned count;if(!(plan>>a.pointer>>a.value>>count))return 4;b.pointer=a.pointer;b.value=a.value;
 for(unsigned i=0;i<count;++i){unsigned lo,hi;if(!(plan>>lo>>hi))return 4;for(unsigned at=lo;at<hi;++at)a.code[at]=b.code[at]=true;}
 for(auto*probe:{&a,&b}){if(!(plan>>count))return 4;for(unsigned i=0;i<count;++i){Packet k;if(!(plan>>k.first>>k.end>>k.base>>k.index))return 4;probe->packets.push_back(k);}}
 Function main,board;for(auto*f:{&main,&board}){if(!(plan>>f->entry>>count))return 4;for(unsigned i=0;i<count;++i){unsigned at,width;if(!(plan>>at>>width))return 4;f->params.push_back({at,width});}}
 if(!(plan>>count))return 4;for(unsigned i=0;i<count;++i){ABI f;unsigned n;if(!(plan>>f.first>>f.end>>n))return 4;for(unsigned j=0;j<n;++j){unsigned at,width;if(!(plan>>at>>width))return 4;f.params.push_back({at,width});}a.functions.push_back(f);b.functions.push_back(f);}
 uint64_t pairs=0,packetPairs=0,boardPairs=0,mainPairs=0,oldCycles=0,newCycles=0,mainOld=0,mainNew=0,cutCount=0,omittedCount=0;unsigned regressions=0;
 auto equal=[&](){if(a.reg.a!=b.reg.a||a.reg.x!=b.reg.x||a.reg.y!=b.reg.y||a.getP()!=b.getP()||a.reg.sp!=b.reg.sp||a.peak!=b.peak||a.writes!=b.writes||a.ioReads!=b.ioReads||a.cuts!=b.cuts||a.boundaries!=b.boundaries||std::memcmp(a.memory+0x100,b.memory+0x100,256)!=0||a.word(a.pointer)!=b.word(b.pointer)||a.word(a.value)!=b.word(b.value))return false;cutCount+=a.cuts.size();omittedCount+=a.omitted;regressions+=b.clock>a.clock;++pairs;return true;};
 if(std::string(argv[4])=="packets"){
  constexpr unsigned edges[]={0,1,2,3,7,8,15,16,127,128,255,256,32767,32768,65534,65535};constexpr unsigned fullEdges[]={0,1,2,255,256,32767,32768,65534,65535};
  auto check=[&](unsigned id,unsigned base,unsigned index,unsigned flags,unsigned context){if(!a.packet(id,base,index,flags,context)||!b.packet(id,base,index,flags,context)||!equal()||a.omitted!=2||b.omitted!=0){std::fprintf(stderr,"packet failure id=%u base=%u index=%u flags=%u pair=%llu\n",id,base,index,flags,(unsigned long long)pairs);return false;}++packetPairs;return true;};
  // Two distinct original recipes (screen/color) cover all base and index
  // words with nine opposing edges; all four physical sites get64raw flags.
  for(unsigned id=0;id<2;++id){for(unsigned base=0;base<65536;++base)for(unsigned index:fullEdges)if(!check(id,base,index,0x20|(base&7),base+index))return 5;for(unsigned index=0;index<65536;++index)for(unsigned base:fullEdges)if(!check(id,base,index,0x20|(index&7),base+index))return 5;}
  for(unsigned id=0;id<4;++id)for(unsigned base:edges)for(unsigned index:edges)for(unsigned bits=0;bits<64;++bits)if(!check(id,base,index,status(bits),bits+base+index))return 5;
 }else{
  std::ofstream cases(argv[5]);if(!cases)return 6;std::array<unsigned char,9>data{};
  auto compare=[&](unsigned cursor,unsigned flags,unsigned sp,bool startup){auto&f=startup?main:board;std::vector<unsigned>args=startup?std::vector<unsigned>{}:std::vector<unsigned>{0x4000,cursor};if(!a.run(f,args,data,flags,sp,startup)||!b.run(f,args,data,flags,sp,startup)||!equal()||a.reg.pc!=b.reg.pc){std::fprintf(stderr,"application failure case=%llu startup=%u\n",(unsigned long long)pairs,startup);return false;}if(a.omitted!=324||b.omitted!=0||a.cuts.size()!=324||b.cuts.size()!=324)return false;
   if(startup){++mainPairs;mainOld+=a.clock-6;mainNew+=b.clock-6;}else{oldCycles+=a.clock-12;newCycles+=b.clock-12;cases<<"{\"case\":"<<boardPairs<<",\"cursor\":"<<cursor<<",\"p\":"<<flags<<",\"sp\":"<<sp<<",\"before\":"<<a.clock-12<<",\"after\":"<<b.clock-12<<",\"additional_hardware_peak\":"<<a.peak<<"}\n";++boardPairs;}
   return true;};
  constexpr unsigned cursors[]={0,1,2,3,4,5,6,7,8,9,127,255},sps[]={16,127,241,249};auto flags=[](unsigned bits){return 0x20|(bits&7)|((bits&8)<<3)|((bits&16)<<3);};
  for(unsigned value=0;value<256;++value)for(unsigned cursor:cursors){data.fill(value);if(!compare(cursor,flags((value+cursor)&31),sps[(value+cursor)&3],false))return 5;}
  for(unsigned pattern=0;pattern<6;++pattern)for(unsigned cursor=0;cursor<256;++cursor){for(unsigned i=0;i<9;++i)data[i]=pattern<3?(i+pattern)%3:((i*37+pattern*61)&255);if(!compare(cursor,flags((pattern+cursor)&31),sps[(pattern+cursor)&3],false))return 5;}
  for(unsigned bits=0;bits<64;++bits)if(!(bits&8)&&!compare(0,status(bits),bits&1?127:241,true))return 5;
 }
 std::printf("{\"status\":\"green\",\"pairs\":%llu,\"packet_pairs\":%llu,\"board_pairs\":%llu,\"main_pairs\":%llu,\"board_body_cycles\":[%llu,%llu],\"main_startup_body_cycles\":[%llu,%llu],\"paired_packet_cuts\":%llu,\"exact_old_private_pointer_preloads_omitted\":%llu,\"regressions\":%u,\"raw_cpu_source_hw_remaining_writes_io_cuts_exact\":true,\"source_boundaries_per_phase\":[%llu,%llu],\"full_parameter_bytes_per_phase\":[%llu,%llu],\"observed_source_function_masks\":[%u,%u]}\n",(unsigned long long)pairs,(unsigned long long)packetPairs,(unsigned long long)boardPairs,(unsigned long long)mainPairs,(unsigned long long)oldCycles,(unsigned long long)newCycles,(unsigned long long)mainOld,(unsigned long long)mainNew,(unsigned long long)cutCount,(unsigned long long)omittedCount,regressions,(unsigned long long)a.sourceBoundaryCount,(unsigned long long)b.sourceBoundaryCount,(unsigned long long)a.parameterBytesChecked,(unsigned long long)b.parameterBytesChecked,a.seenMask,b.seenMask);
}
