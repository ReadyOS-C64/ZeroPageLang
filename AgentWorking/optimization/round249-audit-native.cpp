#include "zeropage_peddle.cpp"
#include <array>
#include <fstream>
#include <iterator>
#include <vector>
#include <cstdio>
struct Event{unsigned address,value;bool operator==(const Event&)const=default;};
struct Fn{unsigned first,end,result;std::vector<std::pair<unsigned,unsigned>>params;};
class Source:public ZeroPagePeddleMachine{
public:
 std::array<unsigned char,65536>initial{};std::array<bool,65536>privateScratch{};std::array<bool,65536>code{};std::array<unsigned,256>hardware{};
 std::vector<Fn>functions;std::array<unsigned,7>roles{};std::vector<std::pair<unsigned,unsigned>>dataRanges;
 std::vector<Event>writes,ioReads,calls,visible,scratchChanges,scratchReads;std::vector<uint64_t>boundaries;std::vector<unsigned>keys;std::array<unsigned char,9>oracleBoard{};
 unsigned origin,limit,pc,op,priorSp,priorA,priorP,hwWrites,callSerial,keyIndex,peak,boardAt,boardCursor,visibleAt;bool audit=false,valid=true,oracleActive=false;
 uint64_t scratchWriteEvents=0,scratchValueChanges=0,scratchReadEvents=0;uint64_t sourceBoundaries=0,parameterBytes=0,seen=0,cycles=0,boards=0,realCalls=0,hardwarePayloads=0;
 struct Return{unsigned pc,sp,serial,target;};std::vector<Return>returns;
 unsigned word(unsigned at)const{return memory[at]|unsigned(memory[at+1])<<8;}
 unsigned stackWord(unsigned sp)const{return memory[0x100+((sp+1)&255)]|unsigned(memory[0x100+((sp+2)&255)])<<8;}
 uint64_t cpu()const{return unsigned(reg.a)|(uint64_t(reg.x)<<8)|(uint64_t(reg.y)<<16)|(uint64_t(getP())<<24)|(uint64_t(reg.sp)<<32);}
 void boundary(unsigned id,bool exit){const auto&f=functions[id];++sourceBoundaries;seen|=uint64_t(1)<<id;boundaries.push_back(id*2+exit);boundaries.push_back(cpu());for(auto[at,width]:f.params)for(unsigned j=0;j<width;++j){boundaries.push_back(memory[at+j]);++parameterBytes;}}
 bool observe(){
  for(unsigned i=0;i<functions.size();++i){const auto&f=functions[i];if(reg.pc==f.first){boundary(i,false);if(i==roles[1]){if(oracleActive||f.params.size()!=2)return false;boardAt=f.params[0].second==9?f.params[0].first:word(f.params[0].first);if(boardAt<0x200||boardAt+9>=0x8000)return false;boardCursor=memory[f.params[1].first];for(unsigned j=0;j<9;++j)oracleBoard[j]=memory[boardAt+j];oracleActive=true;visibleAt=0;visible.clear();constexpr unsigned offsets[]={214,218,222,374,378,382,534,538,542};for(unsigned cell=0;cell<9;++cell){unsigned value=oracleBoard[cell];bool selected=cell==boardCursor;unsigned color=selected?7:value==1?2:value==2?3:15;for(unsigned pixel=0;pixel<9;++pixel){unsigned offset=offsets[cell]+pixel/3*40+pixel%3;bool filled=value==0?selected:value==1?pixel%2==0:pixel!=4;visible.push_back({0x400+offset,filled?160u:32u});visible.push_back({0xd800+offset,filled?color:15u});}}}}
   if(reg.pc>=f.first&&reg.pc<f.end&&memory[reg.pc]==0x60){boundary(i,true);if(i==roles[1]){if(!oracleActive||visibleAt!=162)return false;for(unsigned j=0;j<9;++j)if(memory[boardAt+j]!=oracleBoard[j])return false;oracleActive=false;++boards;}}
  }return true;
 }
 bool load(const char*path){std::ifstream f(path,std::ios::binary);std::vector<unsigned char>b{std::istreambuf_iterator<char>(f),{}};if(b.size()<3)return false;origin=b[0]|unsigned(b[1])<<8;limit=origin+b.size()-2;if(origin!=0x801||limit>=0x3000)return false;for(unsigned i=0;i<65536;++i)initial[i]=(i*29)^(i>>8)^0x73;std::copy(b.begin()+2,b.end(),initial.begin()+origin);initial[0]=0x2f;initial[1]=0x37;return true;}
 bool run(unsigned fn,const std::vector<unsigned>&args,const std::array<unsigned char,9>&board,const std::vector<unsigned>&input,unsigned flags,unsigned sp,bool main){
  audit=false;std::memcpy(memory,initial.data(),65536);resetCpu();clock=0;valid=true;oracleActive=false;writes.clear();scratchChanges.clear();scratchReads.clear();ioReads.clear();calls.clear();boundaries.clear();returns.clear();callSerial=keyIndex=peak=0;keys=input;
  for(unsigned i=0;i<9;++i)memory[0x4000+i]=board[i];const auto&f=functions[fn];if(args.size()!=f.params.size())return false;for(unsigned i=0;i<args.size();++i){auto[at,width]=f.params[i];if(width==9)for(unsigned j=0;j<9;++j)memory[at+j]=board[j];else{if(width>2)return false;for(unsigned j=0;j<width;++j)memory[at+j]=args[i]>>(8*j);}}
  // Explicit deterministic GETIN environment for additional whole-main key
  // replays: LDA harness input port / real RTS. Never rewrite original PRG,
  // source variables, or CPU at a source boundary. Real ROM/IRQ tested in VICE.
  memory[0xffe4]=0xad;memory[0xffe5]=0x30;memory[0xffe6]=0xc1;memory[0xffe7]=0x60;
  memory[0x3000]=0x20;memory[0x3001]=f.first;memory[0x3002]=f.first>>8;memory[0x3003]=0x60;memory[0x100+sp+1]=0xff;memory[0x100+sp+2]=0xcd;
  for(unsigned i=0;i<256;++i)hardware[i]=memory[0x100+i];reg.a=flags^0x56;reg.x=0x9b;reg.y=flags^0xa7;setP(flags);reg.sp=sp;setPc(0x3000);returns.push_back({0xcdff,sp+2,0,0});
  for(unsigned step=0;step<10000000&&reg.pc!=0xce00&&!(main&&reg.pc==0xffe4&&keyIndex==keys.size())&&valid;++step){
   pc=reg.pc;if(pc!=0x3000&&pc!=0x3003&&pc!=0xffe4&&pc!=0xffe7&&!code[pc])return false;if(!observe())return false;op=memory[pc];priorSp=reg.sp;priorA=reg.a;priorP=getP();hwWrites=0;
   if(op==0x20){unsigned target=word(pc+1);if(!code[target]&&target!=0xffe4)return false;++callSerial;++realCalls;calls.push_back({target,priorSp});returns.push_back({pc+2,priorSp,callSerial,target});}
   if(op==0x60&&(returns.empty()||stackWord(priorSp)!=returns.back().pc))return false;
   if(op==0||op==0x40)return false;unsigned popped=memory[0x100+((priorSp+1)&255)];audit=true;stepInstruction();audit=false;if(reg.pc!=0xce00)peak=std::max(peak,(sp-unsigned(reg.sp))&255);
   if(op==0x20&&(hwWrites!=2||reg.sp!=((priorSp-2)&255)||stackWord(reg.sp)!=pc+2))return false;
   if(op==0x48&&(hwWrites!=1||reg.sp!=((priorSp-1)&255)))return false;
   if(op==0x68&&(reg.a!=popped||reg.sp!=((priorSp+1)&255)))return false;
   if(op==0x60){auto r=returns.back();if(reg.pc!=r.pc+1||reg.sp!=r.sp)return false;returns.pop_back();}
  }
  if(!valid||oracleActive)return false;
  if(main){if(reg.pc!=0xffe4||keyIndex!=keys.size()||returns.empty())return false;}else if(reg.pc!=0xce00||reg.sp!=sp+2||!returns.empty())return false;
  for(unsigned i=0;i<9;++i)if(memory[0x4000+i]!=board[i])return false;cycles+=clock;return true;
 }
protected:
 peddle::u8 read(peddle::u16 at)override{unsigned value;if(audit&&at==0xc130){if(keyIndex>=keys.size()){valid=false;value=0;}else value=keys[keyIndex++];}else value=ZeroPagePeddleMachine::read(at);if(audit&&at>=0xd000)ioReads.push_back({at,value});if(audit&&privateScratch[at]){scratchReads.push_back({at,value});++scratchReadEvents;}return value;}
 void write(peddle::u16 at,peddle::u8 value)override{
  if(audit){if(code[at])valid=false;unsigned normalized=value;
   if(at>=0x100&&at<0x200){if(op==0x20){unsigned byte=hwWrites==0?1:0;if(hwWrites>=2||at!=0x100+((priorSp-hwWrites)&255)||value!=(((pc+2)>>(8*byte))&255))valid=false;normalized=0x10000000|(callSerial<<1)|byte;++hardwarePayloads;}
    else if(op==0x48){if(hwWrites||at!=0x100+priorSp||value!=priorA)valid=false;}
    else if(op==0x08){/* Pinned Peddle PUSH_P writes getP() including its stored B field. */ if(hwWrites||at!=0x100+priorSp||value!=priorP)valid=false;}
    else valid=false;hardware[at-0x100]=normalized;++hwWrites;}
   if(oracleActive&&((at>=0x400&&at<0x800)||(at>=0xd800&&at<0xdc00))){if(visibleAt>=visible.size()||visible[visibleAt]!=Event{unsigned(at),unsigned(value)})valid=false;++visibleAt;}
   if(privateScratch[at]){++scratchWriteEvents;if(memory[at]!=value){++scratchValueChanges;scratchChanges.push_back({unsigned(at),unsigned(value)});}}else writes.push_back({unsigned(at),normalized});
  }ZeroPagePeddleMachine::write(at,value);
 }
};
unsigned status(unsigned bits){return 0x20|(bits&15)|((bits&16)<<2)|((bits&32)<<2);}
int main(int argc,char**argv){if(argc!=6)return 2;Source a,b;if(!a.load(argv[1])||!b.load(argv[2]))return 3;std::ifstream plan(argv[3]);unsigned n;if(!(plan>>n)||n>=64)return 4;for(unsigned i=0;i<n;++i){Fn f;unsigned count;if(!(plan>>f.first>>f.end>>f.result>>count))return 4;for(unsigned j=0;j<count;++j){unsigned at,width;if(!(plan>>at>>width))return 4;f.params.push_back({at,width});}a.functions.push_back(f);b.functions.push_back(f);}for(unsigned i=0;i<7;++i){if(!(plan>>a.roles[i])||a.roles[i]>=n)return 4;b.roles[i]=a.roles[i];}if(!(plan>>n))return 4;for(unsigned i=0;i<n;++i){unsigned lo,hi;if(!(plan>>lo>>hi)||lo>=hi||hi>65536)return 4;for(unsigned at=lo;at<hi;++at)a.code[at]=b.code[at]=true;}
 if(!(plan>>n))return 4;for(unsigned i=0;i<n;++i){unsigned at;if(!(plan>>at)||at>=65536)return 4;a.privateScratch[at]=b.privateScratch[at]=true;}
 std::vector<std::pair<unsigned,unsigned>>data;for(unsigned at=0;at<65536;){if(a.code[at]||(at>=0x100&&at<0x200)){++at;continue;}unsigned first=at;while(at<65536&&!a.code[at]&&!(at>=0x100&&at<0x200))++at;data.push_back({first,at});}
 uint64_t pairs=0,oldCycles=0,newCycles=0,regressions=0,hardwareDifferences=0;int64_t worst=0;unsigned maxA=0,maxB=0;std::string mode=argv[4];std::ofstream details(argv[5]);std::array<unsigned char,9>board{};
 auto check=[&](unsigned role,std::vector<unsigned>args,unsigned flags,unsigned sp,bool main,const std::vector<unsigned>&keys,int expected=-1){
  std::vector<unsigned>events=keys;if(mode=="keys"){events.clear();for(unsigned key:keys){events.push_back(key);if(key)events.push_back(0);}}bool x=a.run(a.roles[role],args,board,events,flags,sp,main),y=b.run(b.roles[role],args,board,events,flags,sp,main);bool dataEqual=true;for(auto[lo,hi]:data)if(std::memcmp(a.memory+lo,b.memory+lo,hi-lo)){dataEqual=false;break;}bool equal=dataEqual&&x&&y&&a.cpu()==b.cpu()&&a.reg.pc==b.reg.pc&&a.peak==b.peak&&a.writes==b.writes&&a.scratchReads==b.scratchReads&&a.ioReads==b.ioReads&&a.calls==b.calls&&a.boundaries==b.boundaries&&a.hardware==b.hardware;
  if(expected>=0){unsigned actual=a.reg.a|(a.functions[a.roles[role]].result==2?unsigned(a.reg.x)<<8:0);equal=equal&&actual==unsigned(expected);}
  if(!equal){std::fprintf(stderr,"failure mode=%s pair=%llu role=%u good=%u/%u pc=%04x/%04x CPU=%u ABI=%u calls=%u writes=%u HWroles=%u privateReads=%u finalData=%u expected=%d actual=%u\n",mode.c_str(),(unsigned long long)pairs,role,x,y,a.reg.pc,b.reg.pc,a.cpu()==b.cpu(),a.boundaries==b.boundaries,a.calls==b.calls,a.writes==b.writes,a.hardware==b.hardware,a.scratchReads==b.scratchReads,dataEqual,expected,unsigned(a.reg.a)|(unsigned(a.reg.x)<<8));return false;}
  for(unsigned i=0;i<256;++i)hardwareDifferences+=a.memory[0x100+i]!=b.memory[0x100+i];auto ca=a.clock-(main?6:12),cb=b.clock-(main?6:12);int64_t delta=int64_t(cb)-int64_t(ca);regressions+=delta>0;worst=std::max(worst,delta);oldCycles+=ca;newCycles+=cb;maxA=std::max(maxA,a.peak);maxB=std::max(maxB,b.peak);
  if(mode!="kernels"||delta>0){details<<"{\"case\":"<<pairs<<",\"role\":"<<role<<",\"before\":"<<ca<<",\"after\":"<<cb<<",\"delta\":"<<delta<<",\"additional_hardware_peak\":"<<a.peak<<",\"p\":"<<flags<<",\"sp\":"<<sp<<",\"expected\":"<<expected<<",\"args\":[";for(unsigned i=0;i<args.size();++i){if(i)details<<',';details<<args[i];}details<<"],\"board\":[";for(unsigned i=0;i<9;++i){if(i)details<<',';details<<unsigned(board[i]);}details<<"],\"commands\":[";for(unsigned i=0;i<keys.size();++i){if(i)details<<',';details<<keys[i];}details<<"],\"rom_events\":[";for(unsigned i=0;i<events.size();++i){if(i)details<<',';details<<events[i];}details<<"]}\n";}++pairs;return true;
 };
 constexpr unsigned edges[]={0,1,2,3,7,8,15,16,127,128,255,256,32767,32768,65534,65535},sps[]={16,127,241,249};
 if(mode=="renderer"){
  constexpr unsigned cursors[]={0,1,2,3,4,5,6,7,8,9,127,255};for(unsigned value=0;value<256;++value)for(unsigned cursor:cursors){board.fill(value);if(!check(1,{0x4000,cursor},status(((value+cursor)&7)|(((value+cursor)&8)<<1)|(((value+cursor)&16)<<1)),sps[(value+cursor)&3],false,{}))return 5;}
  for(unsigned pattern=0;pattern<6;++pattern)for(unsigned cursor=0;cursor<256;++cursor){for(unsigned i=0;i<9;++i)board[i]=pattern<3?(i+pattern)%3:(i*37+pattern*61)&255;if(!check(1,{0x4000,cursor},status(((pattern+cursor)&7)|(((pattern+cursor)&8)<<1)|(((pattern+cursor)&16)<<1)),sps[(pattern+cursor)&3],false,{}))return 5;}
 }else if(mode=="startup"){for(unsigned bits=0;bits<64;++bits)if(!(bits&8)&&!check(0,{},status(bits),bits&1?127:241,true,{}))return 5;
 }else if(mode=="keys"){
  for(unsigned key=0;key<256;++key)if(!check(0,{},0x20|((key>>5)&7),241,true,{key}))return 5;
  const std::vector<std::vector<unsigned>>scenarios={{133,32,29,32,17,32,29,32,17,32,157,32,145,32,13},{134,32,29,32,17,32,157,32,145,32,13,29,32,17,32},{133,32,32,0,29,29,32,17,17,32,157,32,145,32,134,32},{134,32,13,29,32,17,32,157,32,145,32,133,32}};
  for(auto keys:scenarios)for(unsigned bits:{0u,7u,48u,55u})if(!check(0,{},status(bits),241,true,keys))return 5;
 }else if(mode=="kernels"){
  auto pixel=[&](unsigned base,unsigned selector,unsigned flags){int expected=-1;if(!(flags&8))expected=(base+(selector>=3?40:0)+(selector>=6?40:0)+(selector==1||selector==4||selector==7?1:selector==2||selector==5||selector==8?2:0))&65535;return check(2,{base,selector},flags,sps[(base+selector)&3],false,{},expected);};
  for(unsigned base=0;base<65536;++base)for(unsigned selector:{0u,3u,6u,8u})if(!pixel(base,selector,0x20|(base&7)))return 5;
  for(unsigned base:edges)for(unsigned selector=0;selector<256;++selector)for(unsigned bits=0;bits<64;++bits)if(!pixel(base,selector,status(bits)))return 5;
  for(unsigned cell=0;cell<256;++cell)for(unsigned selected=0;selected<2;++selected)for(unsigned p=0;p<256;++p){int expected=cell==0?selected:cell==1?(p==0||p==2||p==4||p==6||p==8):p!=4;if(!check(3,{cell,selected,p},status((cell+p)&63),241,false,{},expected))return 5;}
  for(unsigned cell=0;cell<256;++cell)for(unsigned selected=0;selected<2;++selected)if(!check(4,{cell,selected},0x20|(cell&7),241,false,{},selected?7:cell==1?2:cell==2?3:15))return 5;
  for(unsigned cursor=0;cursor<256;++cursor)for(unsigned key=0;key<256;++key){unsigned expected=key==17?(cursor>=6?cursor-6:cursor+3):key==145?(cursor<3?cursor+6:cursor-3):key==29?(cursor==2||cursor==5||cursor==8?cursor-2:cursor+1):key==157?(cursor==0||cursor==3||cursor==6?cursor+2:cursor-1):cursor;if(!check(5,{cursor,key},0x20|((cursor+key)&7),241,false,{},expected&255))return 5;}
  constexpr unsigned order[]={4,0,2,6,8,1,3,5,7};for(unsigned serial=0;serial<19939;++serial){if(serial<19683){unsigned value=serial;for(auto&c:board){c=value%3;value/=3;}}else board.fill(serial-19683);unsigned expected=255;for(unsigned at:order)if(board[at]==0){expected=at;break;}if(!check(6,{0x4000},0x20|(serial&7),241,false,{},expected))return 5;}
 }else return 4;
 std::printf("{\"status\":\"green\",\"pairs\":%llu,\"cycles\":[%llu,%llu],\"regressions\":%llu,\"worst_positive_delta\":%lld,\"hardware_peak\":[%u,%u],\"source_boundaries\":[%llu,%llu],\"full_parameter_bytes\":[%llu,%llu],\"observed_source_masks\":[%llu,%llu],\"real_jsrs\":[%llu,%llu],\"validated_return_payload_bytes\":[%llu,%llu],\"actual_raw_hardware_byte_differences\":%llu,\"independent_board_oracles\":[%llu,%llu],\"private_scratch_write_events\":[%llu,%llu],\"private_scratch_value_changes\":[%llu,%llu],\"private_scratch_read_events\":[%llu,%llu]}\n",(unsigned long long)pairs,(unsigned long long)oldCycles,(unsigned long long)newCycles,(unsigned long long)regressions,(long long)worst,maxA,maxB,(unsigned long long)a.sourceBoundaries,(unsigned long long)b.sourceBoundaries,(unsigned long long)a.parameterBytes,(unsigned long long)b.parameterBytes,(unsigned long long)a.seen,(unsigned long long)b.seen,(unsigned long long)a.realCalls,(unsigned long long)b.realCalls,(unsigned long long)a.hardwarePayloads,(unsigned long long)b.hardwarePayloads,(unsigned long long)hardwareDifferences,(unsigned long long)a.boards,(unsigned long long)b.boards,(unsigned long long)a.scratchWriteEvents,(unsigned long long)b.scratchWriteEvents,(unsigned long long)a.scratchValueChanges,(unsigned long long)b.scratchValueChanges,(unsigned long long)a.scratchReadEvents,(unsigned long long)b.scratchReadEvents);
}
