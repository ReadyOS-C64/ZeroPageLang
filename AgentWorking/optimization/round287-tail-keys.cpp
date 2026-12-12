#include "zeropage_peddle.cpp"
#include <array>
#include <cassert>
#include <fstream>
#include <iostream>
using U=unsigned;
using Bytes=std::vector<uint8_t>;
struct Machine:ZeroPagePeddleMachine {
    uint8_t image[65536]={};
    std::vector<U> effects;
    Bytes cuts;
    U peak, calls;
    void load(const char* path){
        std::ifstream file(path,std::ios::binary);
        assert(file.get()==1 && file.get()==8);
        file.read((char*)image+0x801,0x2000);
        assert(file.eof() && file.gcount()>5000);
    }
    void write(peddle::u16 at,peddle::u8 value)override{
        if((at>=0x400&&at<0x800)||at>=0xd000)effects.push_back((U(at)<<8)|value);
        ZeroPagePeddleMachine::write(at,value);
    }
    unsigned word(U at){return memory[at]+256*memory[at+1];}
    U run(U game,Bytes input,U flags){
        memcpy(memory,image,65536);
        resetCpu();
        clock=peak=calls=0;
        cuts.clear();effects.clear();
        memory[0xffe4]=0xad;memory[0xffe5]=0x30;memory[0xffe6]=0xc1;memory[0xffe7]=0x60;
        memory[0x3000]=0x20;memory[0x3001]=0x0d;memory[0x3002]=8;
        setPc(0x3000);setP(flags);reg.a=flags^0x56;reg.x=0x9b;reg.y=flags^0xa7;reg.sp=241;
        std::vector<U> returns;
        U at=0;
        while(clock<3000000){
            U pc=reg.pc,op=memory[pc],sp=reg.sp;
            if(pc==0xffe4){
                assert(word(game+64)==game);
                cuts.insert(cuts.end(),memory+game,memory+game+66);
                cuts.insert(cuts.end(),{reg.a,reg.x,reg.y,reg.sp,uint8_t(getP())});
                effects.push_back(0x1000000);
                if(at==input.size())return clock-6; // Exclude the harness JSR.
                memory[0xc130]=input[at++];
            }
            assert(op!=0&&op!=0x40);
            if(op==0x60)assert(!returns.empty()&&word(0x101+sp)==returns.back());
            stepInstruction();
            if(op==0x20){
                ++calls;
                assert(sp==reg.sp+2 && word(0x101+reg.sp)==pc+2);
                returns.push_back(pc+2);
            }
            if(op==0x60){
                assert(reg.sp==sp+2&&reg.pc==returns.back()+1);
                returns.pop_back();
            }
            peak=std::max(peak,241u-reg.sp);
        }
        std::abort();
    }
};
int main(int argc,char**argv){
    assert(argc==4);
    Machine a,b;
    a.load(argv[1]);b.load(argv[2]);U game=std::stoul(argv[3],nullptr,16);
    U count=0,before=0,after=0,slower=0,peak=0,calls=0,events=0;
    auto replay=[&](Bytes input,U flags){
        Bytes stream;
        for(auto v:input){stream.push_back(v);if(v)stream.push_back(0);}
        U l=a.run(game,stream,flags),r=b.run(game,stream,flags);
        assert(a.cuts==b.cuts&&a.effects==b.effects&&a.peak==b.peak&&a.calls==b.calls);
        count++;before+=l;after+=r;slower+=r>l;peak=std::max(peak,a.peak);calls+=a.calls;events+=a.effects.size()-stream.size()-1;
    };
    for(U k=0;k<256;k++)replay({uint8_t(k)},0x20|(k>>5));
    for(Bytes keys:std::vector<Bytes>{{133,32,29,32,17,32,29,32,17,32,157,32,145,32,13},{134,32,29,32,17,32,157,32,145,32,13,29,32,17,32},{133,32,32,0,29,29,32,17,17,32,157,32,145,32,134,32},{134,32,13,29,32,17,32,157,32,145,32,133,32}})
        for(U flags:{0x20,0x27,0xe0,0xe7})replay(keys,flags);
    std::cout<<count<<" "<<before<<" "<<after<<" "<<slower<<" "<<peak<<" "<<calls<<" "<<events<<"\n";
}
