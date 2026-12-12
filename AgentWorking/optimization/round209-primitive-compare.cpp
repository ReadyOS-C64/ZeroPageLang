#define main source_proof_main
#include "../proof/compare.cpp"
#undef main
class Kernel:public Machine{
public:
 unsigned word=0,next=0;
 bool execute(unsigned bits,unsigned p,unsigned index){
  memory[word]=bits&255;memory[word+1]=bits>>8;memory[next]=(bits*29+(bits>>8)*73+p*17)&255;
  resetCpu();clock=0;setPc(entry);reg.a=(bits+p*17)^0x56;reg.x=((bits>>8)^p*73)^0x9b;reg.y=(bits^(bits>>8)^p*19)^0xa7;constexpr unsigned contexts[]={16,127,241,249};unsigned sp=contexts[index&3];reg.sp=sp;setP(p);memory[0x100+sp+1]=255;memory[0x100+sp+2]=0xcd;returns.fill({});events.clear();valid=true;serial=0;incoming=0;
  for(unsigned step=0;step<50&&reg.pc!=0xce00&&valid;++step){if(auto it=markers.find(reg.pc);it!=markers.end())for(auto m:it->second)observe(m);ip=reg.pc;op=memory[ip];isp=reg.sp;pushes=0;effective=effectiveRead();if(op==0x60)events.push_back({9,0,0,cpu()});stepInstruction();}
  return valid&&reg.pc==0xce00&&reg.sp==sp+2;
 }
};
int main(int argc,char**argv){
 if(argc<4)return 2;Kernel a,b;b.now=true;if(!a.load(argv[1])||!b.load(argv[2]))return 3;std::ifstream in(argv[3]);unsigned nspan,nmarker,nread,nram;if(!(in>>a.entry>>b.entry>>a.word>>b.word>>a.next>>b.next>>nspan>>nmarker>>nread>>nram))return 4;
 std::vector<Span>spans(nspan);for(auto&s:spans){if(!(in>>s.before>>s.after>>s.size))return 4;for(unsigned j=0;j<s.size;++j)a.canonical[s.before+j]=b.canonical[s.after+j]=s.before+j;}
 for(unsigned i=0;i<nmarker;++i){unsigned ph;Marker m;if(!(in>>ph>>m.pc>>m.line>>m.tag>>m.id>>m.byte>>m.reg)||ph>1)return 4;(ph?b:a).markers[m.pc].push_back(m);}
 for(unsigned i=0;i<nread;++i){unsigned pc;ReadWitness v;if(!(in>>pc>>v.address>>v.byte))return 4;a.readWitnesses[pc]=v;}
 for(unsigned i=0;i<nram;++i){unsigned ph,line,addr;if(!(in>>ph>>line>>addr)||ph>1)return 4;(ph?b:a).ramSources[line]=addr;}
 if(argc>4){bool done=false;for(auto&[pc,markers]:b.markers)for(auto&m:markers)if(m.tag==15&&!done){done=true;if(std::string(argv[4])=="wrong-ram-byte"){++m.reg;b.ramSources[m.line]=m.reg;}else ++m.id;}if(!done)return 4;}
 for(auto*m:{&a,&b}){for(unsigned j=0;j<65536;++j)m->memory[j]=(j*29)^(j>>8)^0x73;std::memcpy(m->memory+m->origin,m->image.data(),m->image.size());}
 uint64_t n=0;auto run=[&](unsigned word,unsigned p){if(!a.execute(word,p,unsigned(n))||!b.execute(word,p,unsigned(n))){std::fprintf(stderr,"kernel actual source RAM/execute guard word=%u P=%u\n",word,p);return false;}if(a.cpu()!=b.cpu()||a.events!=b.events||a.clock-b.clock!=8){std::fprintf(stderr,"kernel mismatch word=%u P=%u rawCPU=%u events=%zu/%zu\n",word,p,a.cpu()==b.cpu(),a.events.size(),b.events.size());return false;}for(auto s:spans)if(std::memcmp(a.memory+s.before,b.memory+s.after,s.size))return false;++n;return true;};
 for(unsigned word=0;word<65536;++word)for(unsigned flags=0;flags<16;++flags){unsigned p=0x20|(flags&1)|((flags&2)<<1)|((flags&4)<<1)|((flags&8)<<3)|((word^(word>>8))&0x92);if(!run(word,p))return 5;}
 for(unsigned hi=0;hi<256;++hi)for(unsigned p=0;p<256;++p)if(!run((hi<<8)|(((p*73)^hi)&255),p))return 6;
 std::printf("{\"status\":\"green\",\"pairs\":%llu,\"cycles_saved_per_pair\":8}\n",(unsigned long long)n);
}
