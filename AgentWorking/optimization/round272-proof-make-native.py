from pathlib import Path
import subprocess
w=Path('build/opt-after/round272');s=Path('build/opt-after/round267/native-base.cpp').read_text();s=s.replace('struct Producer {unsigned kind=0,site=0,serial=0,pc=0,byte=0;};','struct Producer {unsigned kind=0,site=0,serial=0,pc=0,byte=0;bool operator==(const Producer&)const=default;};').replace('struct Link {unsigned id,pc,length,address,value;};','struct Removed {unsigned pc,next,mask,callee;};').replace('std::vector<Link>links;','std::vector<Removed>removed;');s=s.replace('for(const auto&link:p->links)if(at==link.address)valid=false;','if(at>=0x100&&at<0x200)valid=false;');s=s.replace('std::array<unsigned char,65536>initial{};', 'struct HWWrite{unsigned at,value;Producer producer;};std::vector<HWWrite>hwLog;std::array<unsigned char,256>startHardware{};std::array<unsigned char,65536>initial{};').replace('returns.clear();last.fill({});','returns.clear();last.fill({});hwLog.clear();').replace('  reg.a=flags^0x56;', '  for(unsigned i=0;i<256;++i)startHardware[i]=memory[0x100+i];\n  reg.a=flags^0x56;').replace('last[at-0x100]=producer;++hw;', 'last[at-0x100]=producer;hwLog.push_back({at,value,producer});++hw;')
s+='''
constexpr uint64_t A=255,X=uint64_t(255)<<8,Y=uint64_t(255)<<16,C=uint64_t(1)<<24,Z=uint64_t(2)<<24,N=uint64_t(128)<<24,V=uint64_t(64)<<24,D=uint64_t(8)<<24,I=uint64_t(4)<<24,SP=uint64_t(255)<<32,NZ=N|Z,FLAGS=uint64_t(255)<<24,ALL=A|X|Y|FLAGS|SP;
uint64_t unpack(unsigned m){uint64_t out=0;for(auto [k,v]:std::array<std::pair<unsigned,uint64_t>,10>{{{1,A},{2,X},{4,Y},{8,SP},{16,C},{32,N},{64,Z},{128,V},{256,D},{512,I}}})if(m&k)out|=v;return out;}
struct Effect{uint64_t read,write;bool known;};
Effect effect(unsigned op){
 auto e=[](uint64_t r,uint64_t w){return Effect{r,w,true};};
 switch(op){
 case 0xa9:case 0xa5:case 0xad:return e(0,A|NZ);
 case 0xb5:case 0xbd:case 0xa1:return e(X,A|NZ);case 0xb9:case 0xb1:return e(Y,A|NZ);
 case 0xa2:case 0xa6:case 0xae:return e(0,X|NZ);case 0xb6:case 0xbe:return e(Y,X|NZ);
 case 0xa0:case 0xa4:case 0xac:return e(0,Y|NZ);case 0xb4:case 0xbc:return e(X,Y|NZ);
 case 0x85:case 0x8d:return e(A,0);case 0x95:case 0x9d:case 0x81:return e(A|X,0);case 0x99:case 0x91:return e(A|Y,0);
 case 0x86:case 0x8e:return e(X,0);case 0x96:return e(X|Y,0);case 0x84:case 0x8c:return e(Y,0);case 0x94:return e(Y|X,0);
 case 0x69:case 0x65:case 0x6d:case 0xe9:case 0xe5:case 0xed:return e(A|C|D,A|NZ|C|V);
 case 0x75:case 0x7d:case 0x61:case 0xf5:case 0xfd:case 0xe1:return e(A|C|D|X,A|NZ|C|V);
 case 0x79:case 0x71:case 0xf9:case 0xf1:return e(A|C|D|Y,A|NZ|C|V);
 case 0xc9:case 0xc5:case 0xcd:return e(A,NZ|C);case 0xd5:case 0xdd:case 0xc1:return e(A|X,NZ|C);case 0xd9:case 0xd1:return e(A|Y,NZ|C);
 case 0xe0:case 0xe4:case 0xec:return e(X,NZ|C);case 0xc0:case 0xc4:case 0xcc:return e(Y,NZ|C);
 case 0x29:case 0x25:case 0x2d:case 0x09:case 0x05:case 0x0d:case 0x49:case 0x45:case 0x4d:return e(A,A|NZ);
 case 0x35:case 0x3d:case 0x21:case 0x15:case 0x1d:case 0x01:case 0x55:case 0x5d:case 0x41:return e(A|X,A|NZ);
 case 0x39:case 0x31:case 0x19:case 0x11:case 0x59:case 0x51:return e(A|Y,A|NZ);
 case 0x24:case 0x2c:return e(A,NZ|V);
 case 0x0a:case 0x4a:return e(A,A|NZ|C);case 0x2a:case 0x6a:return e(A|C,A|NZ|C);
 case 0x06:case 0x0e:case 0x46:case 0x4e:return e(0,NZ|C);case 0x16:case 0x1e:case 0x56:case 0x5e:return e(X,NZ|C);
 case 0x26:case 0x2e:case 0x66:case 0x6e:return e(C,NZ|C);case 0x36:case 0x3e:case 0x76:case 0x7e:return e(X|C,NZ|C);
 case 0xe6:case 0xee:case 0xc6:case 0xce:return e(0,NZ);case 0xf6:case 0xfe:case 0xd6:case 0xde:return e(X,NZ);
 case 0xaa:return e(A,X|NZ);case 0xa8:return e(A,Y|NZ);case 0x8a:return e(X,A|NZ);case 0x98:return e(Y,A|NZ);
 case 0xe8:case 0xca:return e(X,X|NZ);case 0xc8:case 0x88:return e(Y,Y|NZ);
 case 0x18:case 0x38:return e(0,C);case 0xb8:return e(0,V);
 case 0x90:case 0xb0:return e(C,0);case 0xf0:case 0xd0:return e(Z,0);case 0x10:case 0x30:return e(N,0);case 0x50:case 0x70:return e(V,0);
 case 0x48:return e(A,0);case 0x68:return e(0,A|NZ);case 0x08:return e(FLAGS,0);case 0x28:return e(0,FLAGS);
 case 0xba:return e(SP,X|NZ);case 0x9a:return e(X,SP);case 0x4c:case 0xea:return e(0,0);case 0x20:return e(SP,0);case 0x60:return e(ALL,0);
 default:return{ALL,ALL,false};
 }}
int main(int argc,char**argv){
 if(argc!=5)return 2;Plan p;for(auto&v:p.instruction)v.fill(-1);for(auto&v:p.data)v.fill(-1);std::ifstream plan(argv[3]);
 if(!(plan>>p.base>>p.end>>p.zpSP>>p.zpFP>>p.main>>p.benchmark>>p.outputs))return 4;unsigned n;
 if(!(plan>>n))return 4;for(unsigned i=0;i<n;++i){Ins v;if(!(plan>>v.id>>v.pc[0]>>v.pc[1]>>v.length>>v.owner))return 4;p.instructions.push_back(v);for(unsigned phase=0;phase<2;++phase)if(v.pc[phase]){if(p.instruction[phase][v.pc[phase]]>=0)return 4;p.instruction[phase][v.pc[phase]]=i;}}
 if(!(plan>>n))return 4;for(unsigned i=0;i<n;++i){Data d;if(!(plan>>d.at[0]>>d.at[1]>>d.size))return 4;p.objects.push_back(d);for(unsigned j=0;j<d.size;++j)for(unsigned phase=0;phase<2;++phase){if(p.data[phase][d.at[phase]+j]>=0)return 4;p.data[phase][d.at[phase]+j]=d.at[0]+j;}}
 if(!(plan>>n)||n>=64)return 4;for(unsigned i=0;i<n;++i){Fn f;unsigned count;if(!(plan>>f.pc[0]>>f.pc[1]>>f.fp>>f.sp>>count))return 4;for(unsigned j=0;j<count;++j){std::array<unsigned,3>param;if(!(plan>>param[0]>>param[1]>>param[2]))return 4;f.params.push_back(param);}p.functions.push_back(f);}
 if(!(plan>>n))return 4;for(unsigned i=0;i<n;++i){Marker v;if(!(plan>>v.pc[0]>>v.pc[1]>>v.id>>v.byte>>v.reg)||v.reg>3)return 4;p.markers.push_back(v);}
 if(!(plan>>n))return 4;for(unsigned i=0;i<n;++i){Removed r;if(!(plan>>r.pc>>r.next>>r.mask>>r.callee))return 4;p.removed.push_back(r);}
 Machine a,b;a.phase=0;b.phase=1;a.p=b.p=&p;if(!a.load(argv[1])||!b.load(argv[2]))return 3;
 uint64_t pairs=0,steps=0,oldCycles=0,newCycles=0,regressions=0,hardwareDifferences=0,removedExecutions=0,sourceValues=0,pendingCallEntries=0;int64_t worst=0;unsigned peakA=0,peakB=0,softHighA=0,softHighB=0;
 auto cut=[&](unsigned fn,bool entry){const auto&f=p.functions[fn];++a.sourceCuts;++b.sourceCuts;a.seen|=uint64_t(1)<<fn;b.seen|=uint64_t(1)<<fn;
  if(p.base&&!(entry&&fn==p.main))for(Machine*m:{&a,&b})if(m->word(p.zpFP)!=f.fp||m->word(p.zpSP)!=f.sp)return false;
  for(const auto&param:f.params)for(unsigned j=0;j<param[2];++j){if(a.memory[param[0]+j]!=b.memory[param[1]+j])return false;++a.formalBytes;++b.formalBytes;}return true;};
 auto check=[&](const std::array<unsigned,4>&input,unsigned calls,const std::array<unsigned,2>&expected,unsigned flags,unsigned sp){
  a.resetRun(input,flags,sp);b.resetRun(input,flags,sp);unsigned count=0;uint64_t pending=0;std::array<unsigned,40>permission{};std::array<bool,4>writtenA{},writtenB{};std::array<uint64_t,2>benchStart{},benchCycles{};std::array<unsigned,2>benchReturn{},benchSP{};unsigned softA=0,softB=0;
  while(count++<1000000){
   bool moved;do{moved=false;for(const auto&r:p.removed)if(a.reg.pc==r.pc){
    if(b.reg.pc!=r.next)return report(__LINE__);unsigned op=a.memory[a.reg.pc],length=1,aa=a.reg.a,xx=a.reg.x,yy=a.reg.y,pp=a.getP();auto nz=[&](unsigned value){pp=(pp&0x7d)|(value?0:2)|(value&0x80);};
    switch(op){case 0xa9:aa=a.memory[a.reg.pc+1];nz(aa);length=2;break;case 0xa2:xx=a.memory[a.reg.pc+1];nz(xx);length=2;break;case 0xa0:yy=a.memory[a.reg.pc+1];nz(yy);length=2;break;
     case 0xaa:xx=aa;nz(xx);break;case 0xa8:yy=aa;nz(yy);break;case 0x8a:aa=xx;nz(aa);break;case 0x98:aa=yy;nz(aa);break;
     case 0xe8:xx=(xx+1)&255;nz(xx);break;case 0xca:xx=(xx-1)&255;nz(xx);break;case 0xc8:yy=(yy+1)&255;nz(yy);break;case 0x88:yy=(yy-1)&255;nz(yy);break;
     case 0x18:pp&=~1;break;case 0x38:pp|=1;break;case 0xb8:pp&=~64;break;default:return report(__LINE__);}
    uint64_t writes=unpack(r.mask);auto e=effect(op);if(!e.known||e.write!=writes)return report(__LINE__);uint64_t expectedCPU=aa|(uint64_t(xx)<<8)|(uint64_t(yy)<<16)|(uint64_t(pp)<<24)|(uint64_t(a.reg.sp)<<32);unsigned pc=a.reg.pc;
    if(!a.step()||a.reg.pc!=pc+length||a.cpu()!=expectedCPU||!a.reads.empty()||!a.writes.empty()||!a.io.empty())return report(__LINE__);
    pending|=writes;for(unsigned bit=0;bit<40;++bit)if((writes>>bit)&1)permission[bit]=r.callee;moved=true;++removedExecutions;
   }}while(moved);
   if(a.identity(a.reg.pc)!=b.identity(b.reg.pc)||((a.cpu()^b.cpu())&~pending)||a.memory[a.reg.pc]!=b.memory[b.reg.pc])return report(__LINE__);
   if(a.reg.pc==0xce00){if(pending||!a.returns.empty()||!b.returns.empty()||a.reg.sp!=((sp+2)&255))return report(__LINE__);break;}
   unsigned owner=a.owner(a.reg.pc);bool entry=false;for(unsigned fn=0;fn<p.functions.size();++fn)if(a.reg.pc==p.functions[fn].pc[0]){if(!cut(fn,true))return report(__LINE__);entry=true;}
   if(a.memory[a.reg.pc]==0x60&&owner<p.functions.size()&&!entry)if(!cut(owner,false))return report(__LINE__);
   for(const auto&m:p.markers)if(a.reg.pc==m.pc[0]){uint64_t mask=m.reg==0?A:m.reg==1?X:m.reg==2?Y:C;if(b.reg.pc!=m.pc[1]||(pending&mask)||((a.cpu()^b.cpu())&mask))return report(__LINE__);++sourceValues;}
   unsigned op=a.memory[a.reg.pc];auto e=effect(op);if(pending&&(!e.known||(pending&e.read))){std::fprintf(stderr,"pending value read opcode%02x pending%llx raw CPU equality %u\\n",op,(unsigned long long)pending,a.cpu()==b.cpu());return report(__LINE__);}
   if(pending&&op==0x20){unsigned target=a.word(a.reg.pc+1),fn=p.functions.size();for(unsigned i=0;i<p.functions.size();++i)if(target==p.functions[i].pc[0]&&b.word(b.reg.pc+1)==p.functions[i].pc[1])fn=i;for(unsigned bit=0;bit<40;++bit)if((pending>>bit)&1)if(permission[bit]!=fn+1)return report(__LINE__);++pendingCallEntries;}
   for(Machine*m:{&a,&b})if(m->reg.pc==p.functions[p.benchmark].pc[m->phase]){benchStart[m->phase]=m->clock;benchReturn[m->phase]=m->stack(m->reg.sp)+1;benchSP[m->phase]=(m->reg.sp+2)&255;}
   uint64_t next=pending&~e.write;bool x=a.step(),y=b.step();bool deferred=false;for(const auto&r:p.removed)if(a.reg.pc==r.pc)deferred=true;
   if(!x||!y||((a.cpu()^b.cpu())&~next)||(a.identity(a.reg.pc)!=b.identity(b.reg.pc)&&!deferred)||a.writes!=b.writes||a.reads!=b.reads||a.io!=b.io){std::fprintf(stderr,"case%llu step%u pc%04x/%04x op%02x/%02x good%u/%u CPU%u map%u writes%u reads%u io%u\\n",(unsigned long long)pairs,count,a.pc,b.pc,a.op,b.op,x,y,a.cpu()==b.cpu(),a.identity(a.reg.pc)==b.identity(b.reg.pc),a.writes==b.writes,a.reads==b.reads,a.io==b.io);return report(__LINE__);}pending=next;
   for(Machine*m:{&a,&b}){for(const auto&e:m->writes)if(e.kind==0&&e.at>=0xc110&&e.at<0xc110+2*p.outputs)(m->phase?writtenB:writtenA)[e.at-0xc110]=true;if(benchStart[m->phase]&&m->reg.pc==benchReturn[m->phase]&&m->reg.sp==benchSP[m->phase])benchCycles[m->phase]=m->clock-benchStart[m->phase];if(p.base){unsigned pointer=m->word(p.zpSP);if(pointer>=p.base&&pointer<=p.end)(m->phase?softB:softA)=std::max(m->phase?softB:softA,pointer-p.base);}}
   ++steps;
  }
  if(pending||count>=1000000||a.peak!=b.peak||softA!=softB||!benchCycles[0]||!benchCycles[1])return report(__LINE__);
  for(const auto&d:p.objects)if(std::memcmp(a.memory+d.at[0],b.memory+d.at[1],d.size))return report(__LINE__);
  for(Machine*m:{&a,&b}){if(p.base&&(m->word(p.zpSP)!=p.base||m->word(p.zpFP)!=p.base||m->memory[p.base-1]!=m->initial[p.base-1]||m->memory[p.end]!=m->initial[p.end]))return report(__LINE__);for(unsigned i=0;i<4;++i)if(m->memory[0xc100+i]!=input[i])return report(__LINE__);for(unsigned i=0;i<p.outputs;++i)if(m->word(0xc110+2*i)!=expected[i])return report(__LINE__);if(m->memory[0x3000]!=0x20||m->word(0x3001)!=p.functions[p.main].pc[m->phase]||m->memory[0x3003]!=0x60)return report(__LINE__);}
  for(unsigned i=0;i<2*p.outputs;++i)if(!writtenA[i]||!writtenB[i])return report(__LINE__);
  for(Machine*m:{&a,&b}){std::array<Producer,256>derived{};std::array<unsigned char,256>values=m->startHardware;for(const auto&e:m->hwLog){derived[e.at-0x100]=e.producer;values[e.at-0x100]=e.value;}for(unsigned i=0;i<256;++i)if(m->last[i]!=derived[i]||m->memory[0x100+i]!=values[i])return report(__LINE__);}
  for(unsigned at=0x100;at<0x200;++at)hardwareDifferences+=a.memory[at]!=b.memory[at];
  for(unsigned at=0;at<65536;++at){if((at>=0x100&&at<0x200)||(at>=a.origin&&at<a.limit)||(at>=b.origin&&at<b.limit)||(at>=0x3000&&at<0x3004))continue;if(a.memory[at]!=b.memory[at])return report(__LINE__);}
  uint64_t ca=benchCycles[0],cb=benchCycles[1];oldCycles+=ca;newCycles+=cb;int64_t delta=int64_t(cb)-int64_t(ca);regressions+=delta>0;worst=std::max(worst,delta);peakA=std::max(peakA,a.peak);peakB=std::max(peakB,b.peak);softHighA=std::max(softHighA,softA);softHighB=std::max(softHighB,softB);++pairs;return true;
 };
 std::ifstream cases(argv[4]);std::array<unsigned,4>input;std::array<unsigned,2>expected;unsigned calls,flags,sp;while(cases>>input[0]>>input[1]>>input[2]>>input[3]>>calls>>expected[0]>>expected[1]>>flags>>sp)if(!check(input,calls,expected,flags,sp))return 5;if(!cases.eof()||!pairs)return 4;
 std::printf("{\\"status\\":\\"green\\",\\"pairs\\":%llu,\\"matched_instructions\\":%llu,\\"benchmark_cycles\\":[%llu,%llu],\\"regressions\\":%llu,\\"worst_delta\\":%lld,\\"hardware_peak_including_external_caller\\":[%u,%u],\\"allocated_stack_high_water\\":[%u,%u],\\"source_cuts\\":[%llu,%llu],\\"formal_bytes\\":[%llu,%llu],\\"source_value_bytes\\":%llu,\\"source_masks\\":[%llu,%llu],\\"real_jsrs\\":[%llu,%llu],\\"validated_return_payload_bytes\\":[%llu,%llu],\\"actual_removed_pure_instructions\\":%llu,\\"actual_pending_private_call_entries\\":%llu,\\"changed_raw_hardware_bytes_with_actual_call_provenance\\":%llu}\\n",(unsigned long long)pairs,(unsigned long long)steps,(unsigned long long)oldCycles,(unsigned long long)newCycles,(unsigned long long)regressions,(long long)worst,peakA,peakB,softHighA,softHighB,(unsigned long long)a.sourceCuts,(unsigned long long)b.sourceCuts,(unsigned long long)a.formalBytes,(unsigned long long)b.formalBytes,(unsigned long long)sourceValues,(unsigned long long)a.seen,(unsigned long long)b.seen,(unsigned long long)a.realCalls,(unsigned long long)b.realCalls,(unsigned long long)a.payloadBytes,(unsigned long long)b.payloadBytes,(unsigned long long)removedExecutions,(unsigned long long)pendingCallEntries,(unsigned long long)hardwareDifferences);
}
''';s=s.replace('return false;', 'return report(__LINE__);').replace('struct Ins {','bool report(unsigned line){std::fprintf(stderr,"native validation failed line%u\\n",line);return false;}\nstruct Ins {');(w/'native.cpp').write_text(s);q=subprocess.run(['/usr/bin/clang++','-std=c++20','-O2','-Ithird_party/peddle',str(w/'native.cpp'),*[str(Path('third_party/peddle/Peddle')/n)for n in ['Peddle.cpp','PeddleDebugger.cpp','PeddleDisassembler.cpp','StrWriter.cpp']],'-o',str(w/'native-compare')],capture_output=True,text=True);(w/'native-build.log').write_text(q.stdout+q.stderr);q.check_returncode();print('Built actual pure-deletion, typed source/ABI, independently decoded pending-demand/own-hardware checker',flush=True)
