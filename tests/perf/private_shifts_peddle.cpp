// Link with the shared instruction auditor from verify_private_placement.
// Validate the NMOS old-value and new-value writes individually.
struct Shift {
    unsigned start, low, high, scratch;

    bool run(Machine &m, bool compact) const {
        unsigned v = m.word(low), w = m.word(high);
        auto before = m.clock;
        unsigned oldP = m.getP();
        std::vector<Event> expected, actual;
        for (unsigned address : {low, high}) {
            unsigned value = m.word(address);
            auto add = [&](unsigned at, unsigned byte) {
                expected.push_back({m.canonical(at), byte & 255, 0, 0, 0});
            };
            if (compact) {
                add(address, value);
                add(address, value << 1);
                add(address+1, value >> 8);
                add(address+1, value >> 7);
                add(scratch, value >> 7);
            } else {
                add(scratch, value >> 7);
                add(address, value << 1);
                add(address+1, value >> 7);
            }
        }
        for (unsigned i = 0; i < (compact ? 10u : 22u); ++i) {
            if (!m.step() || !m.io.empty()) return false;
            actual.insert(actual.end(), m.writes.begin(), m.writes.end());
        }
        unsigned result = (w << 1) & 0xffff;
        unsigned flags = (oldP & ~0x83) | (w >> 15) | (result & 0x80) | ((result & 255) ? 0 : 2);
        return actual == expected && m.clock-before == (compact ? 46 : 64) &&
               m.word(low) == ((v << 1) & 65535) && m.word(high) == result &&
               m.memory[scratch] == (result >> 8) && m.reg.a == (result & 255) &&
               m.reg.x == result >> 8 && m.reg.y == m.reg.a && m.getP() == flags;
    }
};

int main(int argc, char **argv) {
    if (argc != 5) return 2;
    Plan p{};
    for (auto &map : p.instruction) map.fill(-1);
    for (auto &map : p.data) map.fill(-1);
    std::ifstream plan(argv[3]), cases(argv[4]);
    unsigned bench, n;
    Shift s[2];
    if (!(plan >> bench)) return 4;
    for (auto &v : s) if (!(plan >> v.start >> v.low >> v.high >> v.scratch)) return 4;
    if (!(plan >> n)) return 4;
    for (unsigned i = 0; i < n; ++i) {
        unsigned x, y;
        if (!(plan >> x >> y)) return 4;
        p.instructions.push_back({i,{x,y},0,1});
        if (x) p.instruction[0].at(x) = i;
        if (y) p.instruction[1].at(y) = i;
    }
    if (!(plan >> n)) return 4;
    for (unsigned i = 0; i < n; ++i) {
        Data d;
        if (!(plan >> d.at[0] >> d.at[1] >> d.size)) return 4;
        p.objects.push_back(d);
        for (unsigned j = 0; j < d.size; ++j)
            for (unsigned k : {0u,1u}) p.data[k].at(d.at[k]+j) = d.at[0]+j;
    }
    p.functions.resize(2);
    p.functions[1].pc[0] = p.functions[1].pc[1] = 0x80d;
    Machine a,b;
    a.p = b.p = &p;
    b.phase = 1;
    if (!a.load(argv[1]) || !b.load(argv[2])) return 4;
    uint64_t pairs=0, cuts=0, paired=0, oldCycles=0, newCycles=0;
    unsigned input, output, width, flags, sp;
    while (cases >> input >> output >> width >> flags >> sp) {
        for (auto *m : {&a,&b}) {
            m->resetRun(1, {}, {}, {}, flags, sp);
            m->setPc(0x80d);
            for (unsigned i = 0; i < 4; ++i) m->memory[0xc100+i] = input >> (8*i);
        }
        uint64_t start=0, ca=0, cb=0, visits=0;
        while (a.reg.pc != 0xce00) {
            if (a.clock > 1000000 || a.cpu() != b.cpu()) return 5;
            if (a.reg.pc == bench) start = a.clock;
            if (a.reg.pc == s[0].start) {
                if (b.reg.pc != s[1].start || !s[0].run(a,false) || !s[1].run(b,true)) return 5;
                ++visits;
                continue;
            }
            if (a.identity(a.reg.pc) != b.identity(b.reg.pc) ||
                a.memory[a.reg.pc] != b.memory[b.reg.pc] || !a.step() || !b.step() ||
                a.cpu() != b.cpu() || a.writes != b.writes || a.reads != b.reads || a.io != b.io) return 5;
            ++paired;
            if (a.op == 0x60 && a.returns.size() == 1) {
                ca = a.clock-start;
                cb = b.clock-start;
            }
        }
        if (b.reg.pc != 0xce00 || !a.returns.empty() || !b.returns.empty() ||
            !start || !visits || ca != cb + 18*visits || a.peak != b.peak || a.realCalls != b.realCalls) return 5;
        for (unsigned i=0; i<width; ++i)
            if (a.memory[0xc110+i] != ((output >> (8*i)) & 255)) return 5;
        for (auto &d : p.objects)
            if (std::memcmp(a.memory+d.at[0], b.memory+d.at[1], d.size)) return 5;
        ++pairs;
        cuts += visits;
        oldCycles += ca;
        newCycles += cb;
    }
    if (!pairs || !cases.eof()) return 4;
    for (auto v : {pairs, paired, cuts, oldCycles, newCycles, a.realCalls, a.payloadBytes})
        std::printf("%llu ", (unsigned long long)v);
    return 0;
}
