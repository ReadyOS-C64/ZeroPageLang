int main(int argc,char**argv){
 if(argc!=5)return 2;Plan p;for(auto&v:p.instruction)v.fill(-1);for(auto&v:p.data)v.fill(-1);std::ifstream plan(argv[3]);
 if(!(plan>>p.base>>p.end>>p.zpSP>>p.zpFP>>p.main>>p.benchmark>>p.outputs))return 4;unsigned n;
 if(!(plan>>n))return 4;for(unsigned i=0;i<n;++i){Ins v;if(!(plan>>v.id>>v.pc[0]>>v.pc[1]>>v.length>>v.owner))return 4;p.instructions.push_back(v);for(unsigned phase=0;phase<2;++phase){if(v.pc[phase]){if(p.instruction[phase][v.pc[phase]]>=0)return 4;p.instruction[phase][v.pc[phase]]=i;}}}
 if(!(plan>>n))return 4;for(unsigned i=0;i<n;++i){Data d;if(!(plan>>d.at[0]>>d.at[1]>>d.size))return 4;p.objects.push_back(d);for(unsigned j=0;j<d.size;++j)for(unsigned phase=0;phase<2;++phase){if(p.data[phase][d.at[phase]+j]>=0)return 4;p.data[phase][d.at[phase]+j]=d.at[0]+j;}}
 if(!(plan>>n)||n>=64)return 4;for(unsigned i=0;i<n;++i){Fn f;unsigned count;if(!(plan>>f.pc[0]>>f.pc[1]>>f.fp>>f.sp>>count))return 4;for(unsigned j=0;j<count;++j){std::array<unsigned,3>param;if(!(plan>>param[0]>>param[1]>>param[2]))return 4;f.params.push_back(param);}p.functions.push_back(f);}
 if(!(plan>>n))return 4;for(unsigned i=0;i<n;++i){Marker v;if(!(plan>>v.pc[0]>>v.pc[1]>>v.id>>v.byte>>v.reg)||v.reg>3)return 4;p.markers.push_back(v);}
 if(!(plan>>n)||n!=1)return 4;for(unsigned i=0;i<n;++i){Packet v;if(!(plan>>v.start[0]>>v.start[1]>>v.end[0]>>v.end[1]>>v.stores>>v.low[0]>>v.low[1]>>v.high[0]>>v.high[1])||!v.stores||v.stores>8)return 4;p.packets.push_back(v);}
 Machine a,b;a.phase=0;b.phase=1;a.p=b.p=&p;if(!a.load(argv[1])||!b.load(argv[2]))return 3;
 uint64_t pairs=0,steps=0,oldCycles=0,newCycles=0,regressions=0,hardwareDifferences=0,packetsExecuted=0,sourceValues=0;int64_t worst=0;unsigned peakA=0,peakB=0,softHighA=0,softHighB=0;
 auto cut=[&](unsigned fn,bool entry){const auto&f=p.functions[fn];++a.sourceCuts;++b.sourceCuts;a.seen|=uint64_t(1)<<fn;b.seen|=uint64_t(1)<<fn;
  if(!(entry&&fn==p.main))for(Machine*m:{&a,&b})if(m->word(p.zpFP)!=f.fp||m->word(p.zpSP)!=f.sp){std::fprintf(stderr,"source ABI fn%u FP%04x expected%04x SP%04x expected%04x\n",fn,m->word(p.zpFP),f.fp,m->word(p.zpSP),f.sp);return false;}
  for(const auto&param:f.params)for(unsigned j=0;j<param[2];++j){if(a.memory[param[0]+j]!=b.memory[param[1]+j])return false;++a.formalBytes;++b.formalBytes;}return true;};
 auto check=[&](const std::array<unsigned,4>&input,unsigned calls,const std::array<unsigned,2>&expected,unsigned flags,unsigned sp){
  a.resetRun(input,flags,sp);b.resetRun(input,flags,sp);unsigned count=0;unsigned packetCount=0;std::array<bool,4>writtenA{},writtenB{};std::array<uint64_t,2>benchStart{},benchCycles{};std::array<unsigned,2>benchReturn{},benchSP{};unsigned softA=0,softB=0;
  while(count++<1000000){
   for(const auto&packet:p.packets)if(a.reg.pc==packet.start[0]){
    if(b.reg.pc!=packet.start[1]||a.cpu()!=b.cpu())return false;
    unsigned low=a.reg.a,high=a.reg.x,oldY=a.reg.y,flags=a.getP(),oldSP=a.reg.sp,lastLiteral=0;
    for(unsigned ph=0;ph<2;++ph){Machine&m=ph?b:a;if(m.memory[packet.low[ph]]!=low||m.memory[packet.high[ph]]!=high)return false;}
    // Execute the actual LDA/STA vs LDY/STY cleanup with exactly equal bus writes.
    for(unsigned k=0;k<packet.stores;++k){
     if(a.memory[a.reg.pc]!=0xa9||b.memory[b.reg.pc]!=0xa0||a.memory[a.reg.pc+1]!=b.memory[b.reg.pc+1])return false;lastLiteral=a.memory[a.reg.pc+1];
     if(!a.step()||!b.step()||!a.reads.empty()||!b.reads.empty()||!a.writes.empty()||!b.writes.empty()||!a.io.empty()||!b.io.empty()||a.reg.a!=lastLiteral||b.reg.y!=lastLiteral)return false;
     unsigned oa=a.memory[a.reg.pc],ob=b.memory[b.reg.pc];if(!((oa==0x85&&ob==0x84)||(oa==0x8d&&ob==0x8c)))return false;
     unsigned aa=oa==0x85?a.memory[a.reg.pc+1]:a.word(a.reg.pc+1),ab=ob==0x84?b.memory[b.reg.pc+1]:b.word(b.reg.pc+1);if(aa!=ab||!((aa>=p.base&&aa<p.end)||(aa>=p.zpSP&&aa<p.zpSP+2)||(aa>=p.zpFP&&aa<p.zpFP+2)))return false;
     if(!a.step()||!b.step()||a.writes!=b.writes||a.writes!=std::vector<Event>{{aa,lastLiteral,0,0,0}}||!a.reads.empty()||!b.reads.empty()||!a.io.empty()||!b.io.empty())return false;
    }
    for(unsigned byte=0;byte<2;++byte){unsigned at=byte?packet.high[0]:packet.low[0],value=byte?high:low;if(a.memory[a.reg.pc]!=(byte?0xae:0xad)||a.word(a.reg.pc+1)!=at)return false;if(!a.step()||a.reads!=std::vector<Event>{{a.canonical(at),value,0,0,0}}||!a.writes.empty()||!a.io.empty())return false;}
    auto exactCPU=[&](unsigned y,unsigned nz){unsigned status=(flags&0x7d)|(nz?0:2)|(nz&0x80);return uint64_t(low)|(uint64_t(high)<<8)|(uint64_t(y)<<16)|(uint64_t(status)<<24)|(uint64_t(oldSP)<<32);};
    if(a.reg.pc!=packet.end[0]||b.reg.pc!=packet.end[1]||a.cpu()!=exactCPU(oldY,high)||b.cpu()!=exactCPU(lastLiteral,lastLiteral))return false;
    for(const auto&m:p.markers)if(a.reg.pc==m.pc[0]){if(b.reg.pc!=m.pc[1]||m.reg>1)return false;unsigned x=m.reg?a.reg.x:a.reg.a,y=m.reg?b.reg.x:b.reg.a;if(x!=y)return false;++sourceValues;}
    // Three real common instructions: CLC; ADC #imm/abs (kills NZ); TAY
    // (kills Y). No branch, Y/NZ input, call or memory write is permitted.
    for(unsigned tail=0;tail<3;++tail){
     unsigned op=a.memory[a.reg.pc];if(op!=b.memory[b.reg.pc]||a.identity(a.reg.pc)!=b.identity(b.reg.pc)||(tail==0?op!=0x18:tail==1?(op!=0x69&&op!=0x6d):op!=0xa8))return false;
     if(!a.step()||!b.step()||a.reads!=b.reads||a.writes!=b.writes||!a.writes.empty()||!a.io.empty()||!b.io.empty()||a.reg.a!=b.reg.a||a.reg.x!=b.reg.x||a.reg.sp!=b.reg.sp)return false;
     if(tail>=1&&a.getP()!=b.getP())return false;
     if(tail==2&&a.cpu()!=b.cpu())return false;
    }
    ++packetCount;++packetsExecuted;
   }
   if(a.identity(a.reg.pc)!=b.identity(b.reg.pc)||a.cpu()!=b.cpu()||a.memory[a.reg.pc]!=b.memory[b.reg.pc]){std::fprintf(stderr,"pre case%llu step%u pc%04x/%04x CPU%u map%u\n",(unsigned long long)pairs,count,a.reg.pc,b.reg.pc,a.cpu()==b.cpu(),a.identity(a.reg.pc)==b.identity(b.reg.pc));return false;}
   if(a.reg.pc==0xce00){if(b.reg.pc!=0xce00||!a.returns.empty()||!b.returns.empty()||a.reg.sp!=((sp+2)&255))return false;break;}
   unsigned owner=a.owner(a.reg.pc);bool entry=false;for(unsigned fn=0;fn<p.functions.size();++fn)if(a.reg.pc==p.functions[fn].pc[0]){if(!cut(fn,true))return false;entry=true;}
   if(a.memory[a.reg.pc]==0x60&&owner<p.functions.size()&&!entry)if(!cut(owner,false))return false;
   for(const auto&m:p.markers)if(a.reg.pc==m.pc[0]){if(b.reg.pc!=m.pc[1])return false;unsigned values[2];for(Machine*c:{&a,&b})values[c->phase]=m.reg==0?c->reg.a:m.reg==1?c->reg.x:m.reg==2?c->reg.y:c->getP()&1;if(values[0]!=values[1])return false;++sourceValues;}
   for(Machine*m:{&a,&b})if(m->reg.pc==p.functions[p.benchmark].pc[m->phase]){benchStart[m->phase]=m->clock;benchReturn[m->phase]=m->stack(m->reg.sp)+1;benchSP[m->phase]=(m->reg.sp+2)&255;}
   bool x=a.step(),y=b.step();bool pending=false;for(const auto&packet:p.packets)if(a.reg.pc==packet.start[0])pending=true;
   if(!x||!y||a.cpu()!=b.cpu()||(a.identity(a.reg.pc)!=b.identity(b.reg.pc)&&!pending)||a.writes!=b.writes||a.reads!=b.reads||a.io!=b.io){std::fprintf(stderr,"post case%llu step%u pc%04x/%04x op%02x/%02x valid%u/%u CPU%u map%u writes%u reads%u io%u\n",(unsigned long long)pairs,count,a.pc,b.pc,a.op,b.op,x,y,a.cpu()==b.cpu(),a.identity(a.reg.pc)==b.identity(b.reg.pc),a.writes==b.writes,a.reads==b.reads,a.io==b.io);return false;}
   for(Machine*m:{&a,&b}){
    for(const auto&e:m->writes)if(e.kind==0&&e.at>=0xc110&&e.at<0xc110+2*p.outputs)(m->phase?writtenB:writtenA)[e.at-0xc110]=true;
    if(benchStart[m->phase]&&m->reg.pc==benchReturn[m->phase]&&m->reg.sp==benchSP[m->phase])benchCycles[m->phase]=m->clock-benchStart[m->phase];
    unsigned pointer=m->word(p.zpSP);if(pointer>=p.base&&pointer<=p.end)(m->phase?softB:softA)=std::max(m->phase?softB:softA,pointer-p.base);
   }
   ++steps;
  }
  if(count>=1000000||a.peak!=b.peak||softA!=softB||!benchCycles[0]||!benchCycles[1])return false;
  if(packetCount!=calls)return false;
  for(const auto&d:p.objects)if(std::memcmp(a.memory+d.at[0],b.memory+d.at[1],d.size))return false;
  for(Machine*m:{&a,&b}){if(m->word(p.zpSP)!=p.base||m->word(p.zpFP)!=p.base||m->memory[p.base-1]!=m->initial[p.base-1]||m->memory[p.end]!=m->initial[p.end])return false;for(unsigned i=0;i<4;++i)if(m->memory[0xc100+i]!=input[i])return false;for(unsigned i=0;i<p.outputs;++i)if(m->word(0xc110+2*i)!=expected[i])return false;if(m->memory[0x3000]!=0x20||m->word(0x3001)!=p.functions[p.main].pc[m->phase]||m->memory[0x3003]!=0x60)return false;}
  for(unsigned i=0;i<2*p.outputs;++i)if(!writtenA[i]||!writtenB[i])return false;
  for(unsigned at=0x100;at<0x200;++at){if(a.memory[at]==b.memory[at])continue;const auto&x=a.last[at-0x100];const auto&y=b.last[at-0x100];if(x.kind!=1||y.kind!=1||x.site!=y.site||x.serial!=y.serial||x.byte!=y.byte||a.memory[at]!=(((x.pc+2)>>(8*x.byte))&255)||b.memory[at]!=(((y.pc+2)>>(8*y.byte))&255)){std::fprintf(stderr,"unattributed hardware byte %04x\n",at);return false;}++hardwareDifferences;}
  for(unsigned at=0;at<65536;++at){if((at>=0x100&&at<0x200)||(at>=a.origin&&at<a.limit)||(at>=b.origin&&at<b.limit)||(at>=0x3000&&at<0x3004))continue;if(a.memory[at]!=b.memory[at]){std::fprintf(stderr,"external RAM %04x\n",at);return false;}}
  uint64_t ca=benchCycles[0],cb=benchCycles[1];oldCycles+=ca;newCycles+=cb;int64_t delta=int64_t(cb)-int64_t(ca);regressions+=delta>0;worst=std::max(worst,delta);peakA=std::max(peakA,a.peak);peakB=std::max(peakB,b.peak);softHighA=std::max(softHighA,softA);softHighB=std::max(softHighB,softB);++pairs;return true;
 };
 std::ifstream cases(argv[4]);std::array<unsigned,4>input;std::array<unsigned,2>expected;unsigned calls,flags,sp;while(cases>>input[0]>>input[1]>>input[2]>>input[3]>>calls>>expected[0]>>expected[1]>>flags>>sp)if(!check(input,calls,expected,flags,sp))return 5;if(!cases.eof()||!pairs)return 4;
 std::printf("{\"status\":\"green\",\"pairs\":%llu,\"matched_instructions\":%llu,\"benchmark_cycles\":[%llu,%llu],\"regressions\":%llu,\"worst_delta\":%lld,\"hardware_peak_including_external_caller\":[%u,%u],\"allocated_stack_high_water\":[%u,%u],\"source_cuts\":[%llu,%llu],\"formal_bytes\":[%llu,%llu],\"source_value_bytes\":%llu,\"source_masks\":[%llu,%llu],\"real_jsrs\":[%llu,%llu],\"validated_return_payload_bytes\":[%llu,%llu],\"actual_word_packet_executions\":%llu,\"changed_raw_hardware_bytes_with_actual_call_provenance\":%llu}\n",(unsigned long long)pairs,(unsigned long long)steps,(unsigned long long)oldCycles,(unsigned long long)newCycles,(unsigned long long)regressions,(long long)worst,peakA,peakB,softHighA,softHighB,(unsigned long long)a.sourceCuts,(unsigned long long)b.sourceCuts,(unsigned long long)a.formalBytes,(unsigned long long)b.formalBytes,(unsigned long long)sourceValues,(unsigned long long)a.seen,(unsigned long long)b.seen,(unsigned long long)a.realCalls,(unsigned long long)b.realCalls,(unsigned long long)a.payloadBytes,(unsigned long long)b.payloadBytes,(unsigned long long)packetsExecuted,(unsigned long long)hardwareDifferences);
}
