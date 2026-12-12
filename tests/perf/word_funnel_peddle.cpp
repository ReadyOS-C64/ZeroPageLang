#include "../../third_party/peddle/zeropage_peddle.cpp"
#include <array>
#include <fstream>
#include <vector>
#include <cstdio>

// Compare real normal-CLI images. Never patch instructions, source types,
// call PCs, return bytes, flags or observations to make the pair agree.
struct Write { unsigned at, value; bool operator==(const Write&) const = default; };
struct Cut { unsigned pc; uint64_t cpu; std::vector<unsigned char> data; bool operator==(const Cut&) const = default; };
struct Function { unsigned first, end; };
class FunnelMachine : public ZeroPagePeddleMachine {
public:
    std::array<unsigned char,65536> image{};
    std::array<bool,65536> code{}, observed{};
    std::vector<Function> functions;
    std::vector<Write> writes;
    std::vector<Cut> cuts;
    std::array<bool,65536> accessed{};
    unsigned sys=0, bench=0, packet=0, done=0, base=0, end=0;
    unsigned pc=0, op=0, sp=0, priorA=0, hardwareWrites=0, peak=0, high=0;
    unsigned calls=0, returnBytes=0, packetCuts=0;
    uint64_t measured=0, entered=0;
    bool audit=false, valid=true;
    struct Return { unsigned pc, sp; };
    std::vector<Return> returns;
    unsigned word(unsigned at) const { return memory[at] | (unsigned(memory[(at+1)&65535])<<8); }
    unsigned top(unsigned at) const { return memory[0x100+((at+1)&255)] | (unsigned(memory[0x100+((at+2)&255)])<<8); }
    uint64_t cpu() const { return reg.a | (uint64_t(reg.x)<<8) | (uint64_t(reg.y)<<16) | (uint64_t(getP())<<24) | (uint64_t(reg.sp)<<32); }
    bool load(const char* path) {
        std::ifstream f(path,std::ios::binary);
        std::vector<unsigned char> bytes((std::istreambuf_iterator<char>(f)),{});
        if(bytes.size()<3) return false;
        for(unsigned i=0;i<65536;++i) image[i]=((i*29)^(i>>8)^0x73)&255;
        unsigned at=bytes[0]|(unsigned(bytes[1])<<8);
        if(at+bytes.size()-2>65536) return false;
        for(unsigned i=2;i<bytes.size();++i) image[at+i-2]=bytes[i];
        image[0]=0x2f;image[1]=0x37;
        return true;
    }
    void cut() {
        Cut c{pc,cpu(),{}};
        for(unsigned at=0;at<65536;++at) if(observed[at]) c.data.push_back(memory[at]);
        cuts.push_back(std::move(c));
    }
    bool run(unsigned a,unsigned b,unsigned flags,unsigned initialSP) {
        std::memcpy(memory,image.data(),65536);resetCpu();clock=0;
        writes.clear();cuts.clear();returns.clear();accessed.fill(false);
        valid=true;audit=false;peak=high=calls=returnBytes=packetCuts=0;measured=entered=0;
        memory[0xc100]=a;memory[0xc101]=a>>8;memory[0xc102]=b;memory[0xc103]=b>>8;
        memory[0x100+((initialSP+1)&255)]=0xff;memory[0x100+((initialSP+2)&255)]=0xcd;
        reg.a=0x56;reg.x=0x9b;reg.y=0xa7;reg.sp=initialSP;setP(flags);setPc(sys);
        returns.push_back({0xcdff,(initialSP+2)&255});
        unsigned benchmarkReturn=0,benchmarkSP=0;
        for(unsigned steps=0;steps<100000 && reg.pc!=0xce00 && valid;++steps) {
            pc=reg.pc;op=memory[pc];sp=reg.sp;priorA=reg.a;hardwareWrites=0;
            if(!code[pc]) return false;
            if(pc==bench){entered=clock;benchmarkReturn=top(sp)+1;benchmarkSP=(sp+2)&255;}
            bool boundary=pc==packet||pc==done;
            if(boundary) ++packetCuts;
            for(const auto& f:functions) if(pc==f.first||(op==0x60&&pc>=f.first&&pc<f.end)) boundary=true;
            if(boundary)cut();
            if(op==0x20){unsigned target=word(pc+1);bool known=false;for(const auto& f:functions)if(f.first==target)known=true;if(!known)return false;returns.push_back({pc+2,sp});++calls;}
            if(op==0x60&&(returns.empty()||top(sp)!=returns.back().pc))return false;
            if(op==0||op==0x40)return false;
            unsigned popped=memory[0x100+((sp+1)&255)];audit=true;stepInstruction();audit=false;
            if(reg.pc!=0xce00)peak=std::max(peak,(initialSP-unsigned(reg.sp))&255);
            if(op==0x20&&(hardwareWrites!=2||reg.sp!=((sp-2)&255)||top(reg.sp)!=pc+2))return false;
            if(op==0x48&&(hardwareWrites!=1||reg.sp!=((sp-1)&255)))return false;
            if(op==0x68&&(reg.a!=popped||reg.sp!=((sp+1)&255)))return false;
            if(op==0x60){auto r=returns.back();if(reg.pc!=r.pc+1||reg.sp!=r.sp)return false;returns.pop_back();}
            if(reg.pc==benchmarkReturn&&reg.sp==benchmarkSP)measured=clock-entered;
        }
        bool arena= !base || (word(0xe0)==base&&word(0xe2)==base&&memory[base-1]==image[base-1]&&memory[end]==image[end]&&high<=end-base);
        return valid&&arena&&reg.pc==0xce00&&reg.sp==((initialSP+2)&255)&&returns.empty()&&packetCuts==4*((flags&8)?10:16)&&measured>0;
    }
protected:
    peddle::u8 read(peddle::u16 at) override { if(audit)accessed[at]=true;return ZeroPagePeddleMachine::read(at); }
    void write(peddle::u16 at,peddle::u8 value) override {
        if(audit){accessed[at]=true;if(code[at])valid=false;
            if(at>=0x100&&at<0x200){
                if(op==0x20){unsigned byte=hardwareWrites==0?1:0;if(hardwareWrites>=2||at!=0x100+((sp-hardwareWrites)&255)||value!=(((pc+2)>>(8*byte))&255))valid=false;++returnBytes;}
                else if(op==0x48){if(hardwareWrites||at!=0x100+sp||value!=priorA)valid=false;}
                else valid=false;
                ++hardwareWrites;
            }else writes.push_back({unsigned(at),unsigned(value)});
            if(base&&at>=base&&at<end)high=std::max(high,unsigned(at)-base+1);
        }
        ZeroPagePeddleMachine::write(at,value);
    }
};
int main(int argc,char**argv){
    if(argc!=4)return 2;FunnelMachine a,b;if(!a.load(argv[1])||!b.load(argv[2]))return 3;
    std::ifstream plan(argv[3]);unsigned n;
    if(!(plan>>a.sys>>a.bench>>a.packet>>a.done>>a.base>>a.end>>n))return 4;
    b.sys=a.sys;b.bench=a.bench;b.packet=a.packet;b.done=a.done;b.base=a.base;b.end=a.end;
    for(unsigned i=0;i<n;++i){Function f;if(!(plan>>f.first>>f.end)||f.end>65536)return 4;a.functions.push_back(f);b.functions.push_back(f);for(unsigned at=f.first;at<f.end;++at)a.code[at]=b.code[at]=true;}
    if(!(plan>>n))return 4;
    for(unsigned i=0;i<n;++i){unsigned lo,hi;if(!(plan>>lo>>hi)||hi>65536)return 4;for(unsigned at=lo;at<hi;++at)a.observed[at]=b.observed[at]=true;}
    for(unsigned at=0x100;at<0x200;++at)a.observed[at]=b.observed[at]=true;
    for(unsigned at=0;at<256;++at)a.observed[at]=b.observed[at]=true;
    for(unsigned at=a.base;at<a.end;++at)a.observed[at]=b.observed[at]=true;
    uint64_t pairs=0,oracles=0,old=0,newer=0,oldTotal=0,newTotal=0,packetCuts=0,cuts=0,calls=0,returns=0;unsigned peakA=0,peakB=0,highA=0,highB=0;std::array<bool,256>zpA{},zpB{};
    auto check=[&](unsigned x,unsigned y,unsigned flags,unsigned sp){
        bool validA=a.run(x,y,flags,sp),validB=b.run(x,y,flags,sp);bool data=true;
        for(unsigned at=0;at<65536;++at)if(!a.code[at]&&a.memory[at]!=b.memory[at]){data=false;break;}
        bool oracle=true;if(!(flags&8)){oracle=a.word(0xc110)==((y?x/y:65535)+1)%65536&&a.word(0xc112)==((x?y/x:65535)+1)%65536;++oracles;}
        bool ok=validA&&validB&&oracle&&data&&a.cpu()==b.cpu()&&a.cuts==b.cuts&&a.writes==b.writes&&a.peak==b.peak&&a.high==b.high&&b.measured<a.measured;
        if(!ok){std::fprintf(stderr,"pair%llu args%u/%u flags%x valid%u/%u oracle%u data%u cpu%u cuts%u writes%u peak%u/%u high%u/%u cycles%llu/%llu\n",(unsigned long long)pairs,x,y,flags,validA,validB,oracle,data,a.cpu()==b.cpu(),a.cuts==b.cuts,a.writes==b.writes,a.peak,b.peak,a.high,b.high,(unsigned long long)a.measured,(unsigned long long)b.measured);return false;}
        ++pairs;old+=a.measured;newer+=b.measured;oldTotal+=a.clock;newTotal+=b.clock;packetCuts+=a.packetCuts;cuts+=a.cuts.size();calls+=a.calls;returns+=a.returnBytes;peakA=std::max(peakA,a.peak);peakB=std::max(peakB,b.peak);highA=std::max(highA,a.high);highB=std::max(highB,b.high);
        for(unsigned at=0;at<256;++at){zpA[at]=zpA[at]||a.accessed[at];zpB[at]=zpB[at]||b.accessed[at];}return true;
    };
    for(unsigned x=0;x<65536;x+=127)for(unsigned y:{0u,1u,2u,3u,7u,255u,256u,257u,32767u,32768u,65535u})if(!check(x,y,0x24,247))return 5;
    for(unsigned bits=0;bits<64;++bits)for(unsigned sp:{127u,247u,253u})if(!check(65535,257,0x20|(bits&7)|((bits&16)<<2)|((bits&32)<<2),sp))return 5;
    unsigned zA=0,zB=0;for(unsigned at=0;at<256;++at){zA+=zpA[at];zB+=zpB[at];}
    std::printf("{\"status\":\"green\",\"pairs\":%llu,\"oracles\":%llu,\"benchmark_cycles\":[%llu,%llu],\"total_cycles\":[%llu,%llu],\"packet_cuts_per_phase\":%llu,\"source_and_packet_cuts_per_phase\":%llu,\"real_jsrs_per_phase\":%llu,\"own_return_bytes_per_phase\":%llu,\"hardware_peak\":[%u,%u],\"arena_highwater\":[%u,%u],\"zero_page_bytes\":[%u,%u]}\n",(unsigned long long)pairs,(unsigned long long)oracles,(unsigned long long)old,(unsigned long long)newer,(unsigned long long)oldTotal,(unsigned long long)newTotal,(unsigned long long)packetCuts,(unsigned long long)cuts,(unsigned long long)calls,(unsigned long long)returns,peakA,peakB,highA,highB,zA,zB);
}
