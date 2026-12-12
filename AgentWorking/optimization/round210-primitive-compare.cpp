#define main source_proof_main
#include "../proof/compare.cpp"
#undef main
class Kernel:public Machine {
public:
 bool execute(unsigned high,unsigned low,unsigned x,unsigned p,unsigned sp){
  resetCpu();clock=0;setPc(entry);reg.a=high;reg.x=x;reg.y=low;reg.sp=sp;setP(p);memory[0x100+sp+1]=255;memory[0x100+sp+2]=0xcd;returns.fill({});events.clear();valid=true;serial=0;incoming=0;
  unsigned seen=0;
  for(unsigned step=0;step<30&&reg.pc!=0xce00&&valid;++step){
   if(auto it=markers.find(reg.pc);it!=markers.end())for(auto m:it->second){unsigned v=value(m.reg);if(v!=(m.byte?high:low)||m.id!=0||m.byte!=seen)return false;++seen;events.push_back({2,m.id,m.byte,v});}
   ip=reg.pc;op=memory[ip];isp=reg.sp;pushes=0;effective=effectiveRead();if(op==0x60)events.push_back({9,0,0,cpu()});stepInstruction();
  }
  return valid&&reg.pc==0xce00&&reg.sp==sp+2&&seen==2;
 }
};
int main(int argc,char**argv){
 if(argc<4)return 2;Kernel a,b;b.now=true;if(!a.load(argv[1])||!b.load(argv[2]))return 3;std::ifstream in(argv[3]);if(!(in>>a.entry>>b.entry))return 4;
 for(unsigned ph=0;ph<2;++ph)for(unsigned byte=0;byte<2;++byte){Marker m{};if(!(in>>m.pc>>m.reg))return 4;m.byte=byte;(ph?b:a).markers[m.pc].push_back(m);}
 for(auto*m:{&a,&b}){for(unsigned i=0;i<65536;++i)m->memory[i]=(i*29)^(i>>8)^0x73;std::memcpy(m->memory+m->origin,m->image.data(),m->image.size());}
 unsigned saved;if(!(in>>saved))return 4;
 uint64_t n=0;auto run=[&](unsigned hi,unsigned lo,unsigned p){unsigned x=(hi*17+lo*29+p*43)^0x9b;constexpr unsigned contexts[]={16,127,241,249};unsigned sp=contexts[n&3];bool ok=a.execute(hi,lo,x&255,p,sp)&&b.execute(hi,lo,x&255,p,sp);if(!ok){std::fprintf(stderr,"kernel source-value/execute failure high=%u low=%u P=%u\n",hi,lo,p);return false;}if(argc>4){b.events[0].id=1;}if(a.cpu()!=b.cpu()||a.events!=b.events||a.clock-b.clock!=saved){std::fprintf(stderr,"kernel mismatch high=%u low=%u P=%u rawCPU=%u\n",hi,lo,p,a.cpu()==b.cpu());return false;}++n;return true;};
 // All high/low word bytes with every C/D/I/V combination. N/Z/B vary
 // independently of the arithmetic data through a deterministic derived mix.
 for(unsigned high=0;high<256;++high)for(unsigned low=0;low<256;++low)for(unsigned bits=0;bits<16;++bits){unsigned p=0x20|(bits&1)|((bits&2)<<1)|((bits&4)<<1)|((bits&8)<<3)|((high^low)&0x92);if(!run(high,low,p))return 5;}
 // Supplement: every supplied status byte and high byte; low is an invertible
 // status-dependent permutation, spanning all word bit patterns too.
 for(unsigned high=0;high<256;++high)for(unsigned p=0;p<256;++p)if(!run(high,((p*73)^high)&255,p))return 6;
 std::printf("{\"status\":\"green\",\"pairs\":%llu,\"cycles_saved_per_pair\":%u}\n",(unsigned long long)n,saved);
}
