// Replay real setup instructions at their assembled addresses. Source facts
// supply the incoming pointer bytes, then the CPU computes the effective address.
#include "zeropage_peddle.cpp"
#include <cassert>
#include <fstream>
#include <iostream>

struct Runner : ZeroPagePeddleMachine {
    unsigned run(unsigned start, unsigned site, unsigned slot, unsigned base,
                 unsigned index, unsigned n, bool decimal) {
        resetCpu();
        setPc(start);
        reg.sp = 0xf0;
        reg.a = base & 255;
        setP(decimal ? 0x29 : 0x21);
        memory[slot] = base;
        memory[slot+1] = base >> 8;
        if (index) memory[index] = n;
        for (unsigned steps=0; reg.pc != site; ++steps) {
            assert(reg.pc >= start && reg.pc < site && steps < 64);
            stepInstruction();
        }
        assert((memory[site] == 0xb1 || memory[site] == 0x91) && memory[site+1] == 0xfb);
        const auto address = memory[0xfb] + 256*memory[0xfc] + reg.y;
        assert(address < 65536);
        return address;
    }
};

int main(int argc, char **argv) {
    assert(argc == 3);
    Runner r;
    std::ifstream f(argv[1],std::ios::binary), plan(argv[2]);
    unsigned origin=f.get();
    origin+=256*f.get();
    assert(origin >= 0x801 && origin <= 0x1000);
    f.read((char*)r.memory+origin,65536-origin);
    unsigned end=origin+f.gcount();
    unsigned start,site,slot,base,index,stride,offset,y,first,last,df,dl;
    unsigned sites=0, binary=0, decimal=0;
    while (plan >> start >> site >> slot >> base >> index >> stride >> offset >> y
                >> first >> last >> df >> dl) {
        assert(start>=origin && start<site && site+1<end && slot>=origin && slot+1<end);
        assert(!index || (index>=origin && index<end && (index<slot || index>slot+1)));
        ++sites;
        for (unsigned i=0;i<(index ? 256u : 1u);++i) {
            const auto addr=r.run(start,site,slot,base,index,i,false);
            assert(addr==base+offset+stride*i+y && addr>=first && addr<=last);
            ++binary;
            if (df<=dl) {
                const auto bcd=r.run(start,site,slot,base,index,i,true);
                assert(bcd>=df && bcd<=dl);
                ++decimal;
            }
        }
    }
    assert(plan.eof() && sites);
    std::cout << sites << ' ' << binary << ' ' << decimal << '\n';
}
