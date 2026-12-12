// Enter at the seed's JMP, before either machine takes its own target.
// Compare ordered accesses for each pixel up to the next result stores.
auto rotate = [&]() {
    if (a.reg.pc != start || b.reg.pc != start || a.cpu() != b.cpu() ||
        (a.getP() & 8) || !a.step() || !b.step() || a.op != 0x4c || b.op != 0x4c)
        return report(__LINE__);
    const auto ca = a.clock, cb = b.clock;
    unsigned filled=0;
    for (unsigned i=0; i<9; ++i) {
        if (a.reg.pc != start+11 || b.reg.pc != fast+22 ||
            a.reg.a != b.reg.a || a.reg.x != b.reg.x || a.reg.y != i || b.reg.y != i ||
            a.reg.sp != b.reg.sp || ((a.getP() ^ b.getP()) & 0x7d)) return report(__LINE__);
        for (unsigned j=0; j<6; ++j) {
            if (!a.step() || !b.step() || a.op != b.op || a.reads != b.reads ||
                a.writes != b.writes || !a.io.empty() || !b.io.empty() || a.hw || b.hw)
                return report(__LINE__);
            if (j==3 || j==5) {
                if (a.reg.pc != (j==3 ? p.inlineAt[0] : p.inlineEnd[0]) ||
                    b.reg.pc != fast+(j==3 ? 34 : 40) || !cut(p.roles[3])) return report(__LINE__);
            }
        }
        if (a.cpu()!=b.cpu()) return report(__LINE__);
        filled += (a.getP() & 1);
        struct Effects {std::vector<Event> ordered,io;};
        auto run = [&](Machine &m, Effects &e) {
            unsigned n=0,drops=0;
            const unsigned next = (i==8) ? stop : (m.phase ? fast+22 : start+11);
            while (m.reg.pc != next) {
                if (++n>60 || !m.step() || m.hw || m.op==0x20 || m.op==0x60)
                    return report(__LINE__);
                for (auto v : m.reads) {
                    if (!m.phase && ((m.op==0xad && v.at==output) ||
                        (m.op==0xac && v.at==formal) || (m.op==0xae && v.at==state+1))) {
                        if ((drops==0 && (v.at!=output || v.value!=a.memory[state])) ||
                            (drops==1 && (v.at!=formal || v.value!=i+1)) ||
                            (drops==2 && (v.at!=state+1 || v.value!=m.reg.x)))
                            return report(__LINE__);
                        ++drops;
                        continue;
                    }
                    e.ordered.push_back(v);
                }
                for (auto v : m.writes) {
                    v.kind=3;
                    e.ordered.push_back(v);
                }
                for (auto v : m.io) e.io.push_back(v);
            }
            return drops==(m.phase ? 0 : (i==8 ? 1 : 3));
        };
        Effects left,right;
        if (!run(a,left) || !run(b,right) || left.ordered!=right.ordered ||
            left.io!=right.io || ((a.cpu()^b.cpu()) & ~(i==8 ? 0ull : 0x82000000ull))) {
            std::fprintf(stderr,"pixel %u A %x B %x cpudiff %llx read/write %zu/%zu IO %zu/%zu\n",i,a.reg.pc,b.reg.pc,(unsigned long long)(a.cpu()^b.cpu()),left.ordered.size(),right.ordered.size(),left.io.size(),right.io.size());
            return report(__LINE__);
        }
    }
    if (a.reg.pc!=stop || b.reg.pc!=stop || a.clock-ca != b.clock-cb+217+6*filled)
        return report(__LINE__);
    coldInlines += filled;
    ++binaryInlines;
    removedPayload+=25;
    return true;
};
if (mode=="grid") {
    // Synthetic binary seed states, with real code, real RAM and all
    // possible masks. Restrict the two pointer target pages to display RAM.
    for (auto *m : {&a,&b}) m->resetRun(p.roles[0],{},board,{},0x20,241);
    for (unsigned mask=0;mask<512;++mask) for (unsigned k=0;k<64;++k) {
        const auto lo=(k*37+mask)&255,hi=(k>>5);
        for (auto *m : {&a,&b}) {
            m->setPc(start);
            m->setP(status(k&~9u));
            m->reg.a=lo;
            m->reg.x=hi;
            m->reg.y=0;
            m->memory[state]=lo;
            m->memory[state+1]=hi;
            m->memory[formal]=0;
            m->memory[counter]=0;
            m->memory[maskLow]=mask;
            m->memory[maskHigh]=mask>>8;
            m->memory[color]=k^mask;
        }
        if (!rotate()) return 5;
    }
    std::printf("{\"status\":\"green\",\"cases\":%llu}\n",(unsigned long long)binaryInlines);
    return 0;
}
