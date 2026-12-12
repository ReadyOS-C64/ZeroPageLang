#include "zeropage_peddle.cpp"
#include <array>
#include <cstdio>
#include <fstream>
#include <iterator>
#include <algorithm>
struct Span {unsigned oldAddress,newAddress,size;};
struct Slot {std::string name;unsigned kind,oldOffset,newOffset,oldSize,newSize;};
struct Frame {std::string name;unsigned oldEntry,newEntry,oldSize,newSize,width;std::vector<Slot>slots;};
struct Event {unsigned address,value;bool write;bool operator==(const Event&)const=default;};
struct Role {unsigned tag,activation,slot,byte,value;bool operator==(const Role&)const=default;};
struct StaticCell {unsigned oldAddress,newAddress,size,kind,fi,si,offset,fp,virtualBefore,virtualAfter,allocatedBefore,allocatedAfter;std::string name;};
struct Marker {unsigned pc,cell,byte,reg,order;int next=-1;};
struct Control {unsigned pc,target,order;};
struct Bridge{unsigned pc,fi;};
struct ReadPoint {unsigned pc,cell,byte,address;};
struct CallTarget {unsigned oldAddress,newAddress;std::string name;};
struct ReturnByte {unsigned identity=0;uint8_t value=0;};
struct Assignment {unsigned cell,byte,value,activation;bool operator==(const Assignment&)const=default;};
struct CallState {unsigned tag,target,registers,sp;bool operator==(const CallState&)const=default;};
struct Active {unsigned fi,base,size,hardwareSp,id;std::array<bool,256> initialized{};std::array<uint8_t,256> values{};};
class Probe:public ZeroPagePeddleMachine {
public:
 unsigned origin=0,end=0,peak=0,softwarePeak=0,initialSp=0,arenaBase=0,arenaSize=0;bool current=false,valid=true;
 std::vector<uint8_t> image;std::array<uint8_t,65536> seeded{};
 std::array<bool,256> covered{},written{};std::vector<Event>bus,hardware_events;std::vector<unsigned>activations;std::vector<Role>roles;std::vector<Active>active;const std::vector<Frame>*frames=nullptr;
 std::array<ReturnByte,256> returnBytes{};
 unsigned returnSerial=0,instructionPc=0,instructionSp=0,pushCount=0;
 uint8_t instructionOp=0;
 void tempFail(const char*why){if(valid)std::fprintf(stderr,"temporary guard %s now=%u PC=%04x op=%02x SP=%u savedSP=%u savedA=%u reads=%u writes=%u\n",why,unsigned(current),instructionPc,instructionOp,unsigned(reg.sp),temporarySp,temporaryA,temporaryReads,temporaryWrites);valid=false;}
 struct Temporary{unsigned push,pop,end;};
 std::vector<Temporary>temporaries;std::array<int,65536>tempPush{},tempPop{};std::array<bool,65536>tempEnd{};std::array<bool,256>deadTemporary{};std::array<bool,65536>deadYReturn{};unsigned loanA=0,loanX=0,loanP=0,loanSp=0;
 int pendingTemporary=-1;unsigned temporarySp=0,temporaryA=0,temporaryReads=0,temporaryWrites=0;
 void configureTemporaries(const std::vector<Temporary>&items){
  temporaries=items;tempPush.fill(-1);tempPop.fill(-1);tempEnd.fill(false);
  for(unsigned k=0;k<items.size();++k){auto t=items[k];if(current)std::abort();
   // Both instruction PCs bind to the OLD image. New image binds only end.
   if(t.push>=65536||t.pop>=65536||t.end>=65536||t.push>=t.pop)std::abort();
  }
 }
 void bindTemporaryPhase(bool now){
  tempPush.fill(-1);tempPop.fill(-1);tempEnd.fill(false);
  for(unsigned k=0;k<temporaries.size();++k){auto t=temporaries[k];
   if(now){if(t.end<origin||t.end>=end||t.push<origin||t.pop>=end||image[t.push-origin]!=0xa8||image[t.pop-origin]!=0x98)std::abort();tempEnd[t.end]=true;tempPush[t.push]=k;tempPop[t.pop]=k;}
   else {if(t.push<origin||t.pop>=end||image[t.push-origin]!=0x48||image[t.pop-origin]!=0x68||tempPush[t.push]!=-1||tempPop[t.pop]!=-1)std::abort();tempPush[t.push]=k;tempPop[t.pop]=k;}
  }
 }
 bool temporaryInstruction()const{return !current&&(tempPush[instructionPc]>=0||tempPop[instructionPc]>=0);}
 void beginHardwareInstruction(){
  instructionPc=reg.pc;instructionSp=reg.sp;instructionOp=memory[reg.pc];pushCount=0;temporaryReads=temporaryWrites=0;
  if(instructionOp==0x20)++returnSerial;
  if(current&&tempEnd[instructionPc])deadTemporary[instructionSp]=true;
  if(current&&tempPush[instructionPc]>=0){if(pendingTemporary!=-1)tempFail("nested register loan");pendingTemporary=tempPush[instructionPc];loanA=reg.a;loanX=reg.x;loanP=getP();loanSp=reg.sp;}
  if(current&&tempPop[instructionPc]>=0&&pendingTemporary!=tempPop[instructionPc])tempFail("unmatched register loan");
  if(!current&&tempPush[instructionPc]>=0){if(pendingTemporary!=-1)tempFail("packet");pendingTemporary=tempPush[instructionPc];temporarySp=reg.sp;temporaryA=reg.a;}
  if(!current&&tempPop[instructionPc]>=0&&pendingTemporary!=tempPop[instructionPc])tempFail("packet");
 }
 void finishHardwareInstruction(){
  if(current){
   if(tempPush[instructionPc]>=0&&(instructionOp!=0xa8||reg.a!=loanA||reg.y!=loanA||reg.x!=loanX||reg.sp!=loanSp||(getP()&~0x82u)!=(loanP&~0x82u)))tempFail("bad register save");
   if(tempPop[instructionPc]>=0){if(instructionOp!=0x98||reg.a!=loanA||reg.y!=loanA||reg.sp!=loanSp)tempFail("bad register restore");pendingTemporary=-1;}
   return;
  }
  if(tempPush[instructionPc]>=0){if(instructionOp!=0x48||reg.sp!=uint8_t(temporarySp-1)||temporaryWrites!=1||temporaryReads)tempFail("packet");}
  if(tempPop[instructionPc]>=0){if(instructionOp!=0x68||reg.sp!=temporarySp||reg.a!=temporaryA||temporaryReads!=1||temporaryWrites)tempFail("packet");pendingTemporary=-1;deadTemporary[temporarySp]=true;}
 }
 bool sameHardware(const Probe&o)const{
  if(hardware_events!=o.hardware_events)return false;
  for(unsigned i=0;i<256;++i){if(deadTemporary[i]!=o.deadTemporary[i])return false;if(deadTemporary[i])continue;auto a=returnBytes[i],b=o.returnBytes[i];if(a.identity!=b.identity)return false;
   if(a.identity){if(memory[0x100+i]!=a.value||o.memory[0x100+i]!=b.value)return false;}
   else if(memory[0x100+i]!=o.memory[0x100+i])return false;
  }
  return true;
 }
 std::vector<StaticCell>staticCells;std::vector<Marker>markers;std::vector<CallTarget>callTargets;std::vector<Control>controls;unsigned incomingOrder=0;std::vector<Bridge>bridges;std::array<int,65536>bridgeAt{};
 std::array<int,65536>cellAt{},markerAt{},callAt{},controlAt{};std::vector<std::array<uint8_t,2>>shadow;
 unsigned softFpAddress=0,softSpAddress=0;std::array<Assignment,256>lastSelected{},lastLogical{};std::array<bool,256>hasSelected{},hasLogical{};
 bool allocatedCell(const StaticCell&c)const{return current?c.allocatedAfter:c.allocatedBefore;}
 bool virtualCell(const StaticCell&c)const{return current?c.virtualAfter:c.virtualBefore;}
 std::vector<ReadPoint>readPoints;std::array<int,65536>readAt{};std::vector<Assignment>readEvents;std::vector<std::array<bool,2>>assigned;
 std::vector<Assignment>assignments;std::vector<CallState>calls;uint64_t virtualAssignments=0,boundaryValues=0;
 void configure(const std::vector<StaticCell>&cells,const std::vector<Marker>&points,const std::vector<CallTarget>&targets,const std::vector<Control>&edges,bool now){
  staticCells=cells;markers=points;callTargets=targets;controls=edges;controlAt.fill(-1);cellAt.fill(-1);markerAt.fill(-1);callAt.fill(-1);shadow.resize(cells.size());
  for(unsigned i=0;i<cells.size();++i){auto c=cells[i];if(!(now?c.allocatedAfter:c.allocatedBefore))continue;for(unsigned b=0;b<c.size;++b){unsigned addr=(now?c.newAddress:c.oldAddress)+b;if((c.kind?(addr<0xc000||addr>=0xd000):(addr<origin||addr>=end))||cellAt[addr]!=-1)std::abort();cellAt[addr]=i;}}
  for(int i=int(markers.size())-1;i>=0;--i){auto&m=markers[i];if(m.pc<origin||m.pc>=end||m.cell>=cells.size()||m.byte>=cells[m.cell].size||m.reg>2)std::abort();m.next=markerAt[m.pc];markerAt[m.pc]=i;}
  for(unsigned i=0;i<controls.size();++i){auto c=controls[i];if(c.pc<origin||c.pc>=end||c.target<origin||c.target>=end)std::abort();controlAt[c.pc]=i;}
  for(unsigned i=0;i<targets.size();++i){unsigned addr=now?targets[i].newAddress:targets[i].oldAddress;if(addr<origin||addr>=end)std::abort();callAt[addr]=i;}
 }
 void configureBridges(const std::vector<Bridge>&items){bridges=items;bridgeAt.fill(-1);for(unsigned i=0;i<items.size();++i){auto b=items[i];if(b.pc<origin||b.pc>=end||bridgeAt[b.pc]!=-1)std::abort();bridgeAt[b.pc]=i;}}
 void configureReads(const std::vector<ReadPoint>&points){
  readPoints=points;readAt.fill(-1);assigned.resize(staticCells.size());
  for(unsigned i=0;i<points.size();++i){auto r=points[i];
   if(r.pc<origin||r.pc+2>=end||r.cell>=staticCells.size()||staticCells[r.cell].kind||r.byte>=staticCells[r.cell].size||r.address<origin||r.address>=end||readAt[r.pc]!=-1)std::abort();
   // These are actual ordinary-RAM absolute read opcodes, never indexed,
   // indirect, RMW, immediate, executable data or a producer-supplied mask.
   auto op=image[r.pc-origin];bool direct=op==0xad||op==0xae||op==0xac||op==0x6d||op==0xed||op==0x2d||op==0x0d||op==0x4d||op==0xcd||op==0xec||op==0xcc||op==0x2c;
   unsigned address=image[r.pc-origin+1]|unsigned(image[r.pc-origin+2])<<8;
   if(!direct||address!=r.address)std::abort();readAt[r.pc]=i;
  }
 }
 void assignment(unsigned cell,unsigned byte,unsigned value,bool physical){
  auto c=staticCells[cell];unsigned id=0;
  if(c.kind){
   if(active.empty()){valid=false;return;}auto&a=active.back();id=a.id;
   unsigned actualFp=memory[softFpAddress]|unsigned(memory[softFpAddress+1])<<8,actualSp=memory[softSpAddress]|unsigned(memory[softSpAddress+1])<<8;
   if(a.fi!=c.fi||a.base!=c.fp||actualFp!=a.base||actualSp!=a.base+a.size||c.si>=(*frames)[a.fi].slots.size()){valid=false;return;}
   auto slot=(*frames)[a.fi].slots[c.si];
   if(slot.kind!=2||offset(slot)!=c.offset||size(slot)!=c.size){valid=false;return;}
   roles.push_back({1,id,c.si,byte,value});a.initialized[c.offset+byte]=true;a.values[c.offset+byte]=value;
   unsigned address=(current?c.newAddress:c.oldAddress)+byte;if(address<arenaBase||address>=arenaBase+arenaSize){valid=false;return;}
   unsigned off=address-arenaBase;lastLogical[off]={cell,byte,value,id};hasLogical[off]=true;
   if(physical){lastSelected[off]=lastLogical[off];hasSelected[off]=true;}
  }
  assigned[cell][byte]=true;shadow[cell][byte]=value;assignments.push_back({cell,byte,value,id});
 }
 int effectiveRead()const{
  unsigned pc=reg.pc,op=memory[pc],zp=memory[(pc+1)&65535],abs=zp|(unsigned(memory[(pc+2)&65535])<<8);
  if((op&3)==1 && (op&0xe0)!=0x80){
   switch((op>>2)&7){
    case 0:{unsigned p=(zp+reg.x)&255;return memory[p]|unsigned(memory[(p+1)&255])<<8;}
    case 1:return zp;case 2:return -1;case 3:return abs;
    case 4:return ((memory[zp]|unsigned(memory[(zp+1)&255])<<8)+reg.y)&65535;
    case 5:return (zp+reg.x)&255;case 6:return (abs+reg.y)&65535;case 7:return (abs+reg.x)&65535;
   }
  }
  switch(op){
   case 0xa6:case 0xa4:case 0x24:case 0xc4:case 0xe4:case 0x06:case 0x26:case 0x46:case 0x66:case 0xc6:case 0xe6:return zp;
   case 0xae:case 0xac:case 0x2c:case 0xcc:case 0xec:case 0x0e:case 0x2e:case 0x4e:case 0x6e:case 0xce:case 0xee:return abs;
   case 0xb6:return (zp+reg.y)&255;
   case 0xb4:case 0x16:case 0x36:case 0x56:case 0x76:case 0xd6:case 0xf6:return (zp+reg.x)&255;
   case 0xbe:return (abs+reg.y)&65535;
   case 0xbc:case 0x1e:case 0x3e:case 0x5e:case 0x7e:case 0xde:case 0xfe:return (abs+reg.x)&65535;
   default:return -1;
  }
 }
 unsigned returnedRegisters()const{return unsigned(reg.a)|(unsigned(reg.x)<<8)|((deadYReturn[reg.pc]?0u:unsigned(reg.y))<<16)|(unsigned(getP())<<24);}
 void before(){
  for(int i=markerAt[reg.pc];i!=-1;i=markers[i].next){auto&m=markers[i];if(incomingOrder>m.order+1)continue;if(!virtualCell(staticCells[m.cell])){valid=false;return;}assignment(m.cell,m.byte,m.reg==0?reg.a:m.reg==1?reg.x:reg.y,false);++virtualAssignments;}
  int readAddress=effectiveRead();if(cellAt[reg.pc]>=0){valid=false;return;}
  if(readAt[reg.pc]>=0){auto r=readPoints[readAt[reg.pc]];
   if(readAddress!=int(r.address)||!assigned[r.cell][r.byte]||memory[r.address]!=shadow[r.cell][r.byte]){valid=false;return;}
   readEvents.push_back({r.cell,r.byte,memory[r.address],0});
  }else if(readAddress>=0&&cellAt[readAddress]>=0){valid=false;return;}
  if(bridgeAt[reg.pc]>=0){if(memory[reg.pc]!=0x20){valid=false;return;}auto b=bridges[bridgeAt[reg.pc]];if(active.empty()||active.back().fi!=b.fi){valid=false;return;}auto&a=active.back();unsigned link=a.base+a.size,fp=memory[softFpAddress]|unsigned(memory[softFpAddress+1])<<8,sp=memory[softSpAddress]|unsigned(memory[softSpAddress+1])<<8;
   if(link<initialSp||link+2>arenaBase+arenaSize||fp!=a.base||sp!=link+2||(memory[link]|unsigned(memory[link+1])<<8)!=a.base){valid=false;return;}covered[link-arenaBase]=covered[link+1-arenaBase]=true;softwarePeak=std::max(softwarePeak,sp-arenaBase);roles.push_back({12,a.id,b.fi,0,fp});}
  auto op=memory[reg.pc];if(op==0x20){unsigned target=memory[reg.pc+1]|unsigned(memory[reg.pc+2])<<8;if(callAt[target]<0){valid=false;return;}calls.push_back({0,unsigned(callAt[target]),unsigned(reg.a)|(unsigned(reg.x)<<8)|(unsigned(reg.y)<<16)|(unsigned(getP())<<24),unsigned(reg.sp)});}
  else if(op==0x60)calls.push_back({1,0,returnedRegisters(),unsigned(reg.sp)});
  if(op==0x20||op==0x60)for(unsigned ci=0;ci<staticCells.size();++ci){auto c=staticCells[ci];
   if(!c.kind)for(unsigned b=0;b<c.size;++b){roles.push_back({op==0x20?8u:9u,unsigned(calls.size()),ci,b,shadow[ci][b]});++boundaryValues;}
   else for(auto&a:active)if(a.fi==c.fi)for(unsigned b=0;b<c.size;++b)if(a.initialized[c.offset+b]){unsigned value=virtualCell(c)?a.values[c.offset+b]:memory[a.base+c.offset+b];roles.push_back({op==0x20?10u:11u,a.id,ci,b,value});++boundaryValues;}
  }

 }
 bool load(const char*path){std::ifstream f(path,std::ios::binary);std::vector<uint8_t>p((std::istreambuf_iterator<char>(f)),{});if(p.size()<3)return false;origin=p[0]|unsigned(p[1])<<8;end=origin+p.size()-2;if(end>=0xc000)return false;image.assign(p.begin()+2,p.end());for(unsigned i=0;i<65536;++i)seeded[i]=(i*29)^(i>>8)^0x73;seeded[0]=0x2f;seeded[1]=0x37;return true;}
 unsigned offset(const Slot&s)const{return current?s.newOffset:s.oldOffset;}
 unsigned size(const Slot&s)const{return current?s.newSize:s.oldSize;}
 void enter(unsigned fi,unsigned fp,unsigned sp){
  const auto&f=(*frames)[fi];unsigned bytes=current?f.newSize:f.oldSize;
  if(fp<initialSp||fp+bytes>arenaBase+arenaSize||sp!=fp+bytes){valid=false;return;}
  if(active.empty()){if(fp!=initialSp){valid=false;return;}}
  else {const auto&p=active.back();if(fp!=p.base+p.size+2||(memory[fp-2]|unsigned(memory[fp-1])<<8)!=p.base){valid=false;return;}covered[fp-2-arenaBase]=covered[fp-1-arenaBase]=true;}
  unsigned id=activations.size();activations.push_back(fi);Active a{fi,fp,bytes,unsigned(reg.sp),id};
  roles.push_back({4,id,0,0,unsigned(reg.a)|(unsigned(reg.x)<<8)|(unsigned(reg.y)<<16)|(unsigned(getP())<<24)});
  roles.push_back({5,id,0,0,unsigned(reg.sp)});
  for(unsigned off=0;off<bytes;++off)covered[fp+off-arenaBase]=true;
  for(unsigned si=0;si<f.slots.size();++si){auto&s=f.slots[si];if(s.kind!=1)continue;for(unsigned b=0;b<size(s);++b){a.initialized[offset(s)+b]=true;a.values[offset(s)+b]=memory[fp+offset(s)+b];roles.push_back({0,id,si,b,memory[fp+offset(s)+b]});}}
  softwarePeak=std::max(softwarePeak,fp+bytes-arenaBase);active.push_back(a);
 }
 void leave(){
  auto a=active.back();auto&f=(*frames)[a.fi];
  roles.push_back({6,a.id,0,0,returnedRegisters()});
  roles.push_back({7,a.id,0,0,unsigned(reg.sp)});
  for(unsigned si=0;si<f.slots.size();++si){auto&s=f.slots[si];if(!s.kind)continue;for(unsigned b=0;b<size(s);++b)if(a.initialized[offset(s)+b]){unsigned address=a.base+offset(s)+b;int ci=cellAt[address];unsigned value=ci>=0&&staticCells[ci].kind&&virtualCell(staticCells[ci])?a.values[offset(s)+b]:memory[address];roles.push_back({2,a.id,si,b,value});}}
  if(f.width)roles.push_back({3,a.id,0,0,unsigned(reg.a)|(f.width==2?unsigned(reg.x)<<8:0)});
  active.pop_back();
 }
 bool run(unsigned entry,unsigned parameter,unsigned seed,unsigned count,unsigned workload,unsigned index,const std::vector<Span>&spans,const std::vector<Frame>&fs,bool now,unsigned softSp,unsigned softFp,unsigned base,unsigned capacity,unsigned prefix){
  current=now;bindTemporaryPhase(now);deadTemporary.fill(false);pendingTemporary=-1;frames=&fs;softFpAddress=softFp;softSpAddress=softSp;hasSelected.fill(false);hasLogical.fill(false);std::memcpy(memory,seeded.data(),65536);std::memcpy(memory+origin,image.data(),image.size());for(auto s:spans)std::memset(memory+(current?s.newAddress:s.oldAddress),0xa5,s.size);
  for(auto c:staticCells)if(!c.kind&&allocatedCell(c))std::memset(memory+(current?c.newAddress:c.oldAddress),0xa5,c.size);
  readEvents.clear();for(auto&v:assigned)v={false,false};assignments.clear();calls.clear();virtualAssignments=0;boundaryValues=0;incomingOrder=0;for(unsigned i=0;i<staticCells.size();++i){auto c=staticCells[i];for(unsigned b=0;b<c.size;++b)shadow[i][b]=allocatedCell(c)?memory[(current?c.newAddress:c.oldAddress)+b]:0xa5;}
  covered.fill(false);written.fill(false);returnBytes.fill({});returnSerial=0;bus.clear();hardware_events.clear();roles.clear();active.clear();activations.clear();valid=true;resetCpu();clock=0;setPc(entry);constexpr unsigned contexts[]={16,127,241,249};unsigned sp=contexts[index&3];reg.sp=sp;reg.a=seed^0x56;reg.x=(seed>>8)^0x9b;reg.y=(count*57)^0xa7;setP(0x20|((seed^count)&0xc7));memory[0x100+sp+1]=0xff;memory[0x100+sp+2]=0xcd;
  arenaBase=base;arenaSize=capacity;initialSp=base+prefix;if(softSp){memory[softSp]=initialSp;memory[softSp+1]=initialSp>>8;memory[softFp]=initialSp;memory[softFp+1]=initialSp>>8;}
  if(parameter){memory[parameter]=seed;if(workload!=13&&workload!=14&&workload!=15&&workload!=16)memory[parameter+1]=seed>>8;}else{memory[0xc100]=seed;memory[0xc101]=seed>>8;memory[0xc102]=workload?count:(seed^(seed>>8)^count)&255;if(!workload)memory[0xc103]=count;memory[0xc110]=0x5a;memory[0xc111]=0xa5;}
  peak=0;softwarePeak=prefix;
  for(unsigned i=0;i<200000&&reg.pc!=0xce00&&valid;++i){if(reg.pc<origin||reg.pc>=end)return false;
   for(unsigned fi=0;fi<fs.size();++fi)if(reg.pc==(current?fs[fi].newEntry:fs[fi].oldEntry)){enter(fi,memory[softFp]|unsigned(memory[softFp+1])<<8,memory[softSp]|unsigned(memory[softSp+1])<<8);break;}
   if(!valid)return false;
   before();if(!valid)return false;
   if(memory[reg.pc]==0x60&&!active.empty()&&reg.sp==active.back().hardwareSp)leave();
   unsigned lastPc=reg.pc,op=memory[lastPc],flags=getP();beginHardwareInstruction();stepInstruction();finishHardwareInstruction();incomingOrder=0;
   if(op==0x20&&pushCount!=2)return false;
   if(controlAt[lastPc]>=0){auto edge=controls[controlAt[lastPc]];bool taken=op==0x20||op==0x4c;
    switch(op){case 0x10:taken=!(flags&0x80);break;case 0x30:taken=flags&0x80;break;case 0x50:taken=!(flags&0x40);break;case 0x70:taken=flags&0x40;break;case 0x90:taken=!(flags&1);break;case 0xb0:taken=flags&1;break;case 0xd0:taken=!(flags&2);break;case 0xf0:taken=flags&2;break;default:break;}
    if(taken){if(reg.pc!=edge.target)return false;incomingOrder=edge.order+1;}
   }
   if(reg.sp<sp)peak=std::max(peak,sp-unsigned(reg.sp));
  }
  if(pendingTemporary!=-1||!valid||reg.pc!=0xce00||reg.sp!=sp+2||!active.empty())return false;
  if(softSp&&((memory[softSp]|unsigned(memory[softSp+1])<<8)!=initialSp||(memory[softFp]|unsigned(memory[softFp+1])<<8)!=initialSp))return false;
  for(unsigned a=sp+1;a<256;++a)if(memory[0x100+a]!=(a==sp+1?0xff:a==sp+2?0xcd:seeded[0x100+a]))return false;
  if(softSp)for(unsigned a=base;a<initialSp;++a)if(memory[a]!=seeded[a])return false;
  for(unsigned off=0;off<capacity;++off)if(written[off]&&!covered[off])return false;
  return true;
 }
 bool sameRam(const Probe&o,const std::vector<Span>&spans,unsigned&exceptions)const{
  if(!sameHardware(o))return false;unsigned top=std::max(end,o.end);if(origin!=o.origin||std::memcmp(memory,o.memory,256)||std::memcmp(memory+0x200,o.memory+0x200,origin-0x200)||activations!=o.activations||roles!=o.roles||assignments!=o.assignments||calls!=o.calls)return false;
  for(unsigned ci=0;ci<staticCells.size();++ci){auto c=staticCells[ci];if(c.kind)continue;for(unsigned b=0;b<c.size;++b){if(shadow[ci][b]!=o.shadow[ci][b])return false;if(allocatedCell(c)&&virtualCell(c)&&memory[c.oldAddress+b]!=0xa5)return false;if(o.allocatedCell(c)&&o.virtualCell(c)&&o.memory[c.newAddress+b]!=0xa5)return false;}}
  for(auto s:spans)for(unsigned b=0;b<s.size;++b){unsigned old=s.oldAddress+b,now=s.newAddress+b;int ci=cellAt[old];if(ci<0){if(memory[old]!=o.memory[now])return false;}else {auto c=staticCells[ci];if(o.cellAt[now]!=ci||old-c.oldAddress!=now-c.newAddress||shadow[ci][old-c.oldAddress]!=o.shadow[ci][now-c.newAddress]||(!virtualCell(c)&&memory[old]!=shadow[ci][old-c.oldAddress])||(!o.virtualCell(c)&&o.memory[now]!=o.shadow[ci][now-c.newAddress])||(virtualCell(c)&&o.virtualCell(c)&&memory[old]!=o.memory[now]))return false;}}

  if(!arenaSize)return !std::memcmp(memory+top,o.memory+top,65536-top);
  if(top>arenaBase||arenaBase!=o.arenaBase||arenaSize!=o.arenaSize||std::memcmp(memory+top,o.memory+top,arenaBase-top)||std::memcmp(memory+arenaBase+arenaSize,o.memory+arenaBase+arenaSize,65536-arenaBase-arenaSize))return false;
  for(unsigned off=0;off<arenaSize;++off)if(memory[arenaBase+off]!=o.memory[arenaBase+off]){
   unsigned address=arenaBase+off;if(address<initialSp||address<o.initialSp||!hasSelected[off]||!o.hasLogical[off]||lastSelected[off]!=o.lastLogical[off]||memory[address]!=lastSelected[off].value||!covered[off]||!o.covered[off])return false;
   auto c=staticCells[lastSelected[off].cell];if(!c.kind||virtualCell(c)||!o.virtualCell(c))return false;++exceptions;
  }
  return true;
 }
protected:
 peddle::u8 read(peddle::u16 a)override{auto value=ZeroPagePeddleMachine::read(a);if(a>=0x100&&a<0x200){
  auto tag=returnBytes[a-0x100];if(tag.identity&&value!=tag.value)tempFail("hardware-read");
  if(temporaryInstruction()){
   ++temporaryReads;if(tempPop[instructionPc]<0||a!=0x100+temporarySp||value!=temporaryA)tempFail("hardware-read");
  }else{
   unsigned normalized=tag.identity?256+tag.identity:unsigned(value);
   if(deadTemporary[a-0x100]){if(!((instructionOp==0x20||instructionOp==0x60||instructionOp==0x28)&&a==0x100+instructionSp))tempFail("hardware-read");normalized=0;}
   hardware_events.push_back({a,normalized,false});
  }
 }if(a>=0xc100&&a<0xc120)bus.push_back({a,value,false});return value;}

 void write(peddle::u16 address,peddle::u8 v)override{
  if(address>=0x100&&address<0x200){ReturnByte tag{};
   if(instructionOp==0x20){unsigned expectedAddress=0x100+((instructionSp-pushCount)&255),pc=(instructionPc+2)&65535;uint8_t expected=pushCount==0?pc>>8:pc;
    if(pushCount>=2||address!=expectedAddress||v!=expected)valid=false;
    tag={returnSerial*2+pushCount+1,v};++pushCount;
   }
   returnBytes[address-0x100]=tag;deadTemporary[address-0x100]=false;
   if(temporaryInstruction()){++temporaryWrites;if(tempPush[instructionPc]<0||address!=0x100+temporarySp||v!=temporaryA)tempFail("hardware-write");}
   else hardware_events.push_back({address,tag.identity?256+tag.identity:unsigned(v),true});
  }
  if(address>=0xc100&&address<0xc120)bus.push_back({address,v,true});
  if(cellAt[address]>=0){unsigned ci=cellAt[address];auto c=staticCells[ci];if(virtualCell(c))valid=false;assignment(ci,address-(current?c.newAddress:c.oldAddress),v,true);}

  if(address>=arenaBase&&address<arenaBase+arenaSize){written[address-arenaBase]=true;if(cellAt[address]<0){hasSelected[address-arenaBase]=false;hasLogical[address-arenaBase]=false;}if(address<initialSp)valid=false;
   for(auto it=active.rbegin();it!=active.rend();++it){auto&a=*it;if(address<a.base||address>=a.base+a.size)continue;auto&f=(*frames)[a.fi];for(unsigned si=0;si<f.slots.size();++si){auto&s=f.slots[si];if(s.kind&&address>=a.base+offset(s)&&address<a.base+offset(s)+size(s)){unsigned b=address-a.base-offset(s);if(cellAt[address]<0)roles.push_back({1,a.id,si,b,v});a.initialized[offset(s)+b]=true;a.values[offset(s)+b]=v;break;}}break;}
  }
  ZeroPagePeddleMachine::write(address,v);
 }
};
unsigned oracle(unsigned mode,unsigned seed,unsigned count,unsigned literal){if(mode==18){unsigned low=seed&255,high=seed>>8;for(unsigned index=0;index<count;++index){unsigned sum=low+index+3;high=((high^129)+(sum>>8))&255;low=sum&255;}return low|(high<<8);}if(mode==17)return 2*(seed&127);if(mode==16)return 2*(seed&127);if(mode==15)return (2*(seed&255)+literal)&65535;if(mode>=10)return mode==11?(seed-literal)&65535:mode==12?(literal-seed)&65535:mode==13?((seed&255)+literal)&255:mode==14?((seed&255)+literal)&65535:(seed+literal)&65535;uint64_t value=seed;if(mode==0){unsigned sample=(seed^(seed>>8)^count)&255;for(unsigned i=0;i<count;++i){unsigned n=(sample+9*i)&255;value+=n<64?3:n<160?256:512;}}else if(mode==1){value+=uint64_t(count)*0x8103+uint64_t(count)*(count-1)/2;}else{value=count<16?uint64_t(seed)<<count:0;for(unsigned i=0;i<count;++i){unsigned e=count-1-i;if(e<16)value+=uint64_t(9*i+0x305)<<e;}}return value&65535;}
int main(int argc,char**argv){if(argc!=4)return 2;Probe old,now;if(!old.load(argv[1])||!now.load(argv[2]))return 3;unsigned oe,ne,op,np,mode,literal,os,of,ns,nf,base,capacity,prefix,spanCount,frameCount;std::ifstream in(argv[3]);if(!(in>>oe>>ne>>op>>np>>mode>>literal>>os>>of>>ns>>nf>>base>>capacity>>prefix>>spanCount>>frameCount))return 4;if(capacity>256||prefix>capacity)return 4;std::vector<Span>spans(spanCount);for(auto&s:spans)if(!(in>>s.oldAddress>>s.newAddress>>s.size))return 4;std::vector<Frame>frames(frameCount);for(auto&f:frames){unsigned slotCount;if(!(in>>f.name>>f.oldEntry>>f.newEntry>>f.oldSize>>f.newSize>>f.width>>slotCount))return 4;f.slots.resize(slotCount);for(auto&s:f.slots)if(!(in>>s.name>>s.kind>>s.oldOffset>>s.newOffset>>s.oldSize>>s.newSize))return 4;}unsigned cellCount,markerCount,callCount,controlCount;if(!(in>>cellCount>>markerCount>>callCount>>controlCount))return 4;
 std::vector<StaticCell>cells(cellCount);for(auto&c:cells)if(!(in>>c.oldAddress>>c.newAddress>>c.size>>c.kind>>c.fi>>c.si>>c.offset>>c.fp>>c.virtualBefore>>c.virtualAfter>>c.allocatedBefore>>c.allocatedAfter>>c.name)||c.size<1||c.size>2)return 4;
 std::vector<Marker>markers[2];for(unsigned i=0;i<markerCount;++i){unsigned phase;Marker m;if(!(in>>phase>>m.pc>>m.cell>>m.byte>>m.reg>>m.order)||phase>1)return 4;markers[phase].push_back(m);}
 std::vector<CallTarget>targets(callCount);for(auto&t:targets)if(!(in>>t.oldAddress>>t.newAddress>>t.name))return 4;
 std::vector<Control>controls[2];for(unsigned i=0;i<controlCount;++i){unsigned phase;Control c;if(!(in>>phase>>c.pc>>c.target>>c.order)||phase>1)return 4;controls[phase].push_back(c);}
 std::vector<ReadPoint>readPoints[2];in>>std::ws;if(in.peek()=='R'){
  std::string tag;unsigned count;if(!(in>>tag>>count)||tag!="READS")return 4;
  for(unsigned i=0;i<count;++i){unsigned phase;ReadPoint r;if(!(in>>phase>>r.pc>>r.cell>>r.byte>>r.address)||phase>1)return 4;readPoints[phase].push_back(r);}
 }
 unsigned bridgeCount;if(!(in>>bridgeCount))return 4;std::vector<Bridge>bridges[2];for(unsigned i=0;i<bridgeCount;++i){unsigned phase;Bridge b;if(!(in>>phase>>b.pc>>b.fi)||phase>1||b.fi>=frames.size())return 4;bridges[phase].push_back(b);}old.configureBridges(bridges[0]);now.configureBridges(bridges[1]);
 old.configure(cells,markers[0],targets,controls[0],false);now.configure(cells,markers[1],targets,controls[1],true);
 std::string temporaryTag;unsigned temporaryCount=0;
 if(in>>temporaryTag){if(temporaryTag!="TEMPORARIES"||!(in>>temporaryCount))return 4;}
 std::vector<Probe::Temporary>temporaries(temporaryCount);for(auto&t:temporaries)if(!(in>>t.push>>t.pop>>t.end))return 4;
 old.configureTemporaries(temporaries);now.configureTemporaries(temporaries);
 std::string deadYTag;unsigned deadYCount=0;if(!(in>>deadYTag>>deadYCount)||deadYTag!="DEAD_Y_RETURNS")return 4;
 for(unsigned k=0;k<deadYCount;++k){unsigned beforePc,afterPc;if(!(in>>beforePc>>afterPc)||beforePc<old.origin||beforePc>=old.end||afterPc<now.origin||afterPc>=now.end||old.image[beforePc-old.origin]!=0x60||now.image[afterPc-now.origin]!=0x60)return 4;old.deadYReturn[beforePc]=true;now.deadYReturn[afterPc]=true;}
 old.configureReads(readPoints[0]);now.configureReads(readPoints[1]);
 uint64_t cases=0,oldCycles=0,newCycles=0,exceptions=0,virtualCount=0,boundaryTotal=0;unsigned peakOld=0,peakNow=0,softOld=0,softNow=0,maxExceptions=0;long long minGain=INT64_MAX,maxGain=INT64_MIN;
 auto check=[&](unsigned seed,unsigned count){unsigned differences=0;if(!old.run(oe,op,seed,count,mode,cases,spans,frames,false,os,of,base,capacity,prefix)||!now.run(ne,np,seed,count,mode,cases,spans,frames,true,ns,nf,base,capacity,prefix)){std::fprintf(stderr,"execution guard seed=%u count=%u\n",seed,count);return false;}unsigned result=op?now.reg.a|unsigned(now.reg.x)<<8:now.memory[0xc110]|unsigned(now.memory[0xc111])<<8,expected=oracle(mode,seed,count,literal);
 if(old.readEvents!=now.readEvents||result!=expected||old.reg.a!=now.reg.a||old.reg.x!=now.reg.x||old.reg.y!=now.reg.y||old.reg.sp!=now.reg.sp||old.getP()!=now.getP()||old.bus!=now.bus||!old.sameRam(now,spans,differences)||now.peak>old.peak||now.softwarePeak>old.softwarePeak){std::fprintf(stderr,"mismatch seed=%u count=%u A=%u/%u X=%u/%u Y=%u/%u P=%u/%u result=%u expected=%u assignments_equal=%u calls_equal=%u bus_equal=%u\n",seed,count,old.reg.a,now.reg.a,old.reg.x,now.reg.x,old.reg.y,now.reg.y,old.getP(),now.getP(),result,expected,unsigned(old.assignments==now.assignments),unsigned(old.calls==now.calls),unsigned(old.bus==now.bus));return false;}++cases;virtualCount+=now.virtualAssignments;boundaryTotal+=now.boundaryValues;oldCycles+=old.clock;newCycles+=now.clock;exceptions+=differences;maxExceptions=std::max(maxExceptions,differences);peakOld=std::max(peakOld,old.peak);peakNow=std::max(peakNow,now.peak);softOld=std::max(softOld,old.softwarePeak);softNow=std::max(softNow,now.softwarePeak);auto gain=static_cast<long long>(old.clock)-static_cast<long long>(now.clock);minGain=std::min(minGain,gain);maxGain=std::max(maxGain,gain);return true;};
 for(unsigned seed=0;seed<65536;++seed)if(!check(seed,1))return 5;
 if(!op){constexpr unsigned edges[]={0,1,2,127,128,254,255,256,257,511,0x7fff,0x8000,0x80ff,0xff00,0xfffe,0xffff};for(unsigned seed:edges)for(unsigned count=0;count<256;++count)if(!check(seed,count))return 6;}
 std::printf("{\"cases\":%llu,\"binary_oracles\":%llu,\"cycles\":[%llu,%llu],\"gain_range\":[%lld,%lld],\"peak\":[%u,%u],\"software_peak\":[%u,%u],\"dead_frame_byte_differences\":%llu,\"max_dead_frame_bytes\":%u,\"virtual_assignment_events\":%llu,\"source_boundary_value_checks\":%llu}\n",(unsigned long long)cases,(unsigned long long)cases,(unsigned long long)oldCycles,(unsigned long long)newCycles,minGain,maxGain,peakOld,peakNow,softOld,softNow,(unsigned long long)exceptions,maxExceptions,(unsigned long long)virtualCount,(unsigned long long)boundaryTotal);}
