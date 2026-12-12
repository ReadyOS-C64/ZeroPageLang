from pathlib import Path
import subprocess
w=Path('build/opt-after/round271');old=Path('build/opt-after/round270/native.cpp').read_text();s=old[:old.index('unsigned status(')];s=s.replace('struct Producer {unsigned kind=0,site=0,serial=0,pc=0,byte=0;};','struct Producer {unsigned kind=0,site=0,serial=0,pc=0,byte=0;bool operator==(const Producer&)const=default;};')
a=s.index('struct Packet ');b=s.index('class Machine:');s=s[:a]+'''struct Marker{unsigned pc[2],reg;};
struct Inline{unsigned call,oldjoin,newentry,newjoin,slow[2],oldret[2],newret[2];};
struct Plan {Inline in;std::vector<Marker>markers;std::vector<Ins>instructions;std::vector<Fn>functions;std::vector<Data>objects;std::array<unsigned,8>roles;unsigned inlineAt[2],inlineEnd[2];std::array<std::array<int,65536>,2>instruction{},data{};};
'''+s[b:];s=s.replace('std::array<unsigned char,65536>initial{};', 'struct HWWrite{unsigned at,value;Producer producer;};std::vector<HWWrite>hwLog;std::array<unsigned char,256>startHardware{};std::array<unsigned char,65536>initial{};');s=s.replace('returns.clear();last.fill({});','returns.clear();last.fill({});hwLog.clear();');s=s.replace('  reg.a=flags^0x56;', '  for(unsigned at=0;at<256;++at)startHardware[at]=memory[0x100+at];\n  reg.a=flags^0x56;');s=s.replace('reads.push_back({canonical(at),value,0,0,0});','if(at>=0x100&&at<0x200){std::fprintf(stderr,"explicit raw hardware observer with no value mask %04x\\n",at);valid=false;}reads.push_back({canonical(at),value,0,0,0});');s=s.replace('last[at-0x100]=producer;++hw;', 'last[at-0x100]=producer;hwLog.push_back({at,value,producer});++hw;');s+='''unsigned status(unsigned bits){return 0x20|(bits&15)|((bits&16)<<2)|((bits&32)<<2);}
int main(int argc,char**argv){if(argc!=5)return 2;Plan p;for(auto&v:p.instruction)v.fill(-1);for(auto&v:p.data)v.fill(-1);std::ifstream plan(argv[3]);unsigned n;if(!(plan>>n))return 4;
 for(unsigned i=0;i<n;++i){Ins v;if(!(plan>>v.id>>v.pc[0]>>v.pc[1]>>v.length>>v.owner))return 4;p.instructions.push_back(v);for(unsigned phase=0;phase<2;++phase){if(v.pc[phase]==65536)continue;if(p.instruction[phase][v.pc[phase]]>=0)return 4;p.instruction[phase][v.pc[phase]]=i;}}
 if(!(plan>>n))return 4;for(unsigned i=0;i<n;++i){Data d;if(!(plan>>d.at[0]>>d.at[1]>>d.size))return 4;p.objects.push_back(d);for(unsigned j=0;j<d.size;++j)for(unsigned phase=0;phase<2;++phase){if(p.data[phase][d.at[phase]+j]>=0)return 4;p.data[phase][d.at[phase]+j]=d.at[0]+j;}}
 if(!(plan>>n)||n>=64)return 4;for(unsigned i=0;i<n;++i){Fn f;unsigned count;if(!(plan>>f.pc[0]>>f.pc[1]>>f.result>>count))return 4;for(unsigned j=0;j<count;++j){std::array<unsigned,3>param;if(!(plan>>param[0]>>param[1]>>param[2]))return 4;f.params.push_back(param);}p.functions.push_back(f);}
 for(auto&role:p.roles)if(!(plan>>role)||role>=p.functions.size())return 4;if(!(plan>>p.inlineAt[0]>>p.inlineAt[1]>>p.inlineEnd[0]>>p.inlineEnd[1]))return 4;
 if(!(plan>>n))return 4;for(unsigned i=0;i<n;++i){Marker m;if(!(plan>>m.pc[0]>>m.pc[1]>>m.reg)||m.reg>3)return 4;p.markers.push_back(m);}
 if(!(plan>>p.in.call>>p.in.oldjoin>>p.in.newentry>>p.in.newjoin>>p.in.slow[0]>>p.in.slow[1]>>p.in.oldret[0]>>p.in.oldret[1]>>p.in.newret[0]>>p.in.newret[1]))return 4;
 Machine a,b;a.phase=0;b.phase=1;a.p=b.p=&p;if(!a.load(argv[1])||!b.load(argv[2]))return 3;
 uint64_t pairs=0,steps=0,oldCycles=0,newCycles=0,regressions=0,hardwareDifferences=0,binaryInlines=0,coldInlines=0,removedPayload=0;unsigned peakA=0,peakB=0;int64_t worst=0;std::array<unsigned char,9>board{};std::string mode=argv[4];
 auto cut=[&](unsigned fn){const auto&f=p.functions[fn];++a.sourceCuts;++b.sourceCuts;a.seen|=uint64_t(1)<<fn;b.seen|=uint64_t(1)<<fn;for(const auto&param:f.params)for(unsigned j=0;j<param[2];++j){if(a.memory[param[0]+j]!=b.memory[param[1]+j])return report(__LINE__);++a.formalBytes;++b.formalBytes;}return true;};
 auto check=[&](unsigned role,const std::vector<unsigned>&args,unsigned flags,unsigned sp,bool main,const std::vector<unsigned>&keys,int expected=-1){
  a.resetRun(p.roles[role],args,board,keys,flags,sp);b.resetRun(p.roles[role],args,board,keys,flags,sp);if(!a.valid||!b.valid)return report(__LINE__);unsigned count=0;std::vector<std::pair<unsigned,unsigned>>pairedCalls;
  auto pairedWrites=[&](){if(a.writes.size()!=b.writes.size())return false;for(unsigned i=0;i<a.writes.size();++i){auto x=a.writes[i],y=b.writes[i];if(x.kind==1&&y.kind==1){if(std::find(pairedCalls.begin(),pairedCalls.end(),std::pair{x.serial,y.serial})==pairedCalls.end())return false;x.serial=y.serial=0;}if(x!=y)return false;}return true;};
  auto equal=[&](){return a.cpu()==b.cpu()&&a.identity(a.reg.pc)==b.identity(b.reg.pc);};
  auto registers=[&](){return uint32_t(a.cpu())==uint32_t(b.cpu());};
  auto innerPosition=[&](){if(a.identity(a.reg.pc)==b.identity(b.reg.pc))return true;if(a.reg.pc==p.in.slow[0]&&b.reg.pc==p.in.slow[1])return true;for(unsigned i=0;i<2;++i)if(a.reg.pc==p.in.oldret[i]&&b.reg.pc==p.in.newret[i])return true;return false;};
  while(count++<10000000){
   if(a.reg.pc==p.in.call){
    // Actual source call projection, not an invented after callable entry.
    if(b.reg.pc!=p.in.newentry||a.cpu()!=b.cpu()||a.memory[a.reg.pc]!=0x20||!cut(p.roles[2]))return report(__LINE__);
    unsigned beforeSP=a.reg.sp;uint64_t beforeCPU=a.cpu();unsigned depthA=a.returns.size(),depthB=b.returns.size();bool decimal=a.getP()&8;
    if(!a.step()||a.reg.sp!=((beforeSP-2)&255)||b.reg.sp!=beforeSP||uint32_t(a.cpu())!=uint32_t(beforeCPU)||!a.reads.empty()||!a.io.empty()||a.writes.size()!=2||a.returns.size()!=depthA+1)return report(__LINE__);
    for(const auto&e:a.writes)if(e.kind!=1)return report(__LINE__);
    bool joined=false;
    for(unsigned packetStep=0;packetStep<64;++packetStep){
     if(!registers()||a.reg.sp!=((beforeSP-2)&255)||b.reg.sp!=beforeSP||a.returns.size()!=depthA+1||b.returns.size()!=depthB)return report(__LINE__);
     if(a.reg.pc==p.in.slow[0]){
      if(!decimal||b.reg.pc!=p.in.slow[1]||a.memory[a.reg.pc]!=0x4c||b.memory[b.reg.pc]!=0x20||a.word(a.reg.pc+1)!=p.functions[p.roles[2]].pc[0]||b.word(b.reg.pc+1)!=p.functions[p.roles[2]].pc[1])return report(__LINE__);
      pairedCalls.push_back({a.serial,b.serial+1});
      if(!a.step()||!b.step()||!equal()||!a.writes.empty()||b.writes.size()!=2||!a.reads.empty()||!b.reads.empty()||!a.io.empty()||!b.io.empty())return report(__LINE__);
      for(const auto&e:b.writes)if(e.kind!=1)return report(__LINE__);
      ++coldInlines;joined=true;break;
     }
     int ret=-1;for(unsigned i=0;i<2;++i)if(a.reg.pc==p.in.oldret[i])ret=i;
     if(ret>=0){
      if(decimal||b.reg.pc!=p.in.newret[ret]||a.memory[a.reg.pc]!=0x60||b.memory[b.reg.pc]!=0x4c||b.word(b.reg.pc+1)!=p.in.newjoin)return report(__LINE__);
      if(!a.step()||!b.step()||a.cpu()!=b.cpu()||a.reg.pc!=p.in.oldjoin||b.reg.pc!=p.in.newjoin||a.returns.size()!=depthA||b.returns.size()!=depthB||!a.reads.empty()||!b.reads.empty()||!a.writes.empty()||!b.writes.empty()||!a.io.empty()||!b.io.empty()||!cut(p.roles[2]))return report(__LINE__);
      ++binaryInlines;removedPayload+=2;joined=true;break;
     }
     if(a.identity(a.reg.pc)!=b.identity(b.reg.pc)||a.memory[a.reg.pc]!=b.memory[b.reg.pc])return report(__LINE__);
     if(!a.step()||!b.step()||!registers()||!innerPosition()||a.writes!=b.writes||a.reads!=b.reads||a.io!=b.io)return report(__LINE__);
     for(const auto&e:a.writes)if(e.kind!=0||e.at>=0x100&&e.at<0x200)return report(__LINE__);
     ++steps;
    }
    if(!joined||!equal())return report(__LINE__);
    continue;
   }
   if(!equal()||a.memory[a.reg.pc]!=b.memory[b.reg.pc])return report(__LINE__);
   for(const auto&m:p.markers)if(a.reg.pc==m.pc[0]){uint64_t observed=m.reg==0?255:m.reg==1?uint64_t(255)<<8:m.reg==2?uint64_t(255)<<16:uint64_t(1)<<24;if(b.reg.pc!=m.pc[1]||((a.cpu()^b.cpu())&observed))return report(__LINE__);}
   if(main&&a.reg.pc==0xffe4&&a.keyIndex==a.keys.size()){if(b.reg.pc!=0xffe4||b.keyIndex!=b.keys.size()||a.returns.empty()||b.returns.empty())return report(__LINE__);break;}
   if(a.reg.pc==0xce00){if(main||b.reg.pc!=0xce00||!a.returns.empty()||!b.returns.empty()||a.reg.sp!=((sp+2)&255))return report(__LINE__);break;}
   unsigned own=a.owner(a.reg.pc);bool source=false;for(unsigned fn=0;fn<p.functions.size();++fn)if(a.reg.pc==p.functions[fn].pc[0]){if(!cut(fn))return report(__LINE__);source=true;}
   if(a.memory[a.reg.pc]==0x60&&own<p.functions.size()&&!source)if(!cut(own))return report(__LINE__);
   if(a.reg.pc==p.inlineAt[0]||a.reg.pc==p.inlineEnd[0])if(!cut(p.roles[3]))return report(__LINE__);
   if(a.memory[a.reg.pc]==0x20){if(b.memory[b.reg.pc]!=0x20)return report(__LINE__);pairedCalls.push_back({a.serial+1,b.serial+1});}
   bool x=a.step(),y=b.step();if(!x||!y||!(equal()||(a.reg.pc==p.in.call&&b.reg.pc==p.in.newentry&&a.cpu()==b.cpu()))||!pairedWrites()||a.reads!=b.reads||a.io!=b.io){std::fprintf(stderr,"case%llu step%u pc%04x/%04x op%02x/%02x good%u/%u cpu%u pcmap%u writes%u reads%u io%u\\n",(unsigned long long)pairs,count,a.pc,b.pc,a.op,b.op,x,y,a.cpu()==b.cpu(),a.identity(a.reg.pc)==b.identity(b.reg.pc),pairedWrites(),a.reads==b.reads,a.io==b.io);return report(__LINE__);}
   ++steps;
  }
  if(count>=10000000||a.oracleActive||b.oracleActive||b.peak>a.peak)return report(__LINE__);
  for(const auto&d:p.objects)if(std::memcmp(a.memory+d.at[0],b.memory+d.at[1],d.size))return report(__LINE__);
  for(Machine*m:{&a,&b})if(m->memory[0x3000]!=0x20||m->word(0x3001)!=p.functions[p.roles[role]].pc[m->phase]||m->memory[0x3003]!=0x60)return report(__LINE__);
  // Rebuild each last writer from its own actual hardware bus journal. Every
  // actual JSR/RTS already validated its own physical PC+2 payload and SP.
  // Unwritten cells retain the actual own initial bytes; eliminated old-only
  // writes have no invented after producer or normalized payload.
  for(Machine*m:{&a,&b}){
   std::array<Producer,256>derived{};std::array<unsigned char,256>values=m->startHardware;
   for(const auto&e:m->hwLog){derived[e.at-0x100]=e.producer;values[e.at-0x100]=e.value;}
   for(unsigned i=0;i<256;++i)if(m->last[i]!=derived[i]||m->memory[0x100+i]!=values[i])return report(__LINE__);
  }
  for(unsigned at=0x100;at<0x200;++at)hardwareDifferences+=a.memory[at]!=b.memory[at];
  for(auto [lo,hi]:std::array<std::pair<unsigned,unsigned>,4>{{{0,0x100},{0x200,std::min(a.origin,b.origin)},{std::max(a.limit,b.limit),0x3000},{0x3004,65536}}})if(std::memcmp(a.memory+lo,b.memory+lo,hi-lo))return report(__LINE__);
  if(expected>=0&&(a.reg.a|(p.functions[p.roles[role]].result==2?unsigned(a.reg.x)<<8:0))!=unsigned(expected))return report(__LINE__);
  auto ca=a.clock-(main?6:12),cb=b.clock-(main?6:12);oldCycles+=ca;newCycles+=cb;int64_t delta=int64_t(cb)-int64_t(ca);regressions+=delta>0;worst=std::max(worst,delta);peakA=std::max(peakA,a.peak);peakB=std::max(peakB,b.peak);++pairs;return true;
 };
''';tail=old[old.index(' constexpr unsigned sps[]'):old.index(' std::fprintf(stderr,"actual moved packet events')];tail=tail.replace('if(mode=="adverse-early"){if(!check(7,{0x400,0xd800,0,255,255},0x24,241,false,{}))return 5;}', 'if(mode=="adverse-early"||mode=="adverse-deci"||mode=="adverse-observer"){unsigned index=mode=="adverse-observer"?227:255;if(!check(7,{0x400,0xd800,0,index,index},mode=="adverse-deci"?0x2c:0x24,241,false,{}))return 5;}');s+=tail;s+=''' std::printf("{\\"status\\":\\"green\\",\\"pairs\\":%llu,\\"matched_instructions\\":%llu,\\"cycles\\":[%llu,%llu],\\"regressions\\":%llu,\\"worst_delta\\":%lld,\\"hardware_peak\\":[%u,%u],\\"source_cuts\\":[%llu,%llu],\\"formal_bytes\\":[%llu,%llu],\\"source_masks\\":[%llu,%llu],\\"real_jsrs\\":[%llu,%llu],\\"validated_return_payload_bytes\\":[%llu,%llu],\\"changed_raw_hardware_bytes_with_actual_call_provenance\\":%llu,\\"board_oracles\\":[%llu,%llu],\\"binary_inlines\\":%llu,\\"decimal_real_calls\\":%llu,\\"removed_binary_payload_writes\\":%llu}\\n",(unsigned long long)pairs,(unsigned long long)steps,(unsigned long long)oldCycles,(unsigned long long)newCycles,(unsigned long long)regressions,(long long)worst,peakA,peakB,(unsigned long long)a.sourceCuts,(unsigned long long)b.sourceCuts,(unsigned long long)a.formalBytes,(unsigned long long)b.formalBytes,(unsigned long long)a.seen,(unsigned long long)b.seen,(unsigned long long)a.realCalls,(unsigned long long)b.realCalls,(unsigned long long)a.payloadBytes,(unsigned long long)b.payloadBytes,(unsigned long long)hardwareDifferences,(unsigned long long)a.boards,(unsigned long long)b.boards,(unsigned long long)binaryInlines,(unsigned long long)coldInlines,(unsigned long long)removedPayload);
}
''';(w/'native.cpp').write_text(s);cmd=['/usr/bin/clang++','-std=c++20','-O2','-Ithird_party/peddle',str(w/'native.cpp'),*[str(Path('third_party/peddle/Peddle')/n)for n in ['Peddle.cpp','PeddleDebugger.cpp','PeddleDisassembler.cpp','StrWriter.cpp']],'-o',str(w/'native')];p=subprocess.run(cmd,capture_output=True,text=True);(w/'native-build.log').write_text(p.stdout+p.stderr);p.check_returncode();print('built checked real inline/source/full-state/own-hardware Peddle engine',flush=True)
