// Execute the real guard to the decimal JSR or the binary continuation.
// Only the seed can return a different status bit, specifically C.
auto guard = [&](bool &pending) {
    if (pending || a.reg.pc != start || b.reg.pc != start ||
        a.cpu() != b.cpu() || (a.getP() & 1)) return report(__LINE__);
    const bool decimal = a.getP() & 8;
    const unsigned index = a.memory[formal];
    if (index >= 9 || b.memory[formal] != index) return report(__LINE__);
    const unsigned exitPC = decimal ? stop - 3 : stop;
    struct Trace { std::vector<Event> reads, writes; uint64_t cycles; };
    auto execute = [&](Machine &m, Trace &trace) {
        const auto initial = m.clock;
        unsigned steps = 0;
        while (m.reg.pc != exitPC) {
            if (++steps > 20 || m.reg.pc < start || m.reg.pc >= stop - 3 ||
                !m.step() || m.hw || !m.io.empty()) return false;
            for (auto e : m.reads) trace.reads.push_back(e);
            for (auto e : m.writes) trace.writes.push_back(e);
        }
        trace.cycles = m.clock - initial;
        return true;
    };
    Trace x, y;
    if (!execute(a, x) || !execute(b, y) || x.reads != y.reads || x.writes != y.writes)
        return report(__LINE__);
    if (decimal) {
        if (!x.reads.empty() || !x.writes.empty() || x.cycles != 9 ||
            a.reg.a != 16 || (a.getP() & 0xcb) != 9) return report(__LINE__);
        ++coldInlines;
    } else {
        if (x.writes.size() != 2 || x.writes[0].at != state ||
            x.writes[1].at != state+1 || x.writes[0].value != a.reg.a ||
            x.writes[1].value != a.reg.x) return report(__LINE__);
        if (!index) {
            if (!(a.getP() & 1) || (b.getP() & 1)) return report(__LINE__);
            pending = true;
        }
    }
    if (x.cycles != y.cycles + (decimal ? 0 : index ? 4 : 2) ||
        (a.cpu() ^ b.cpu()) != (uint64_t(pending) << 24)) return report(__LINE__);
    ++binaryInlines;
    return true;
};
if (mode == "grid") {
    for (auto *m : {&a,&b}) m->resetRun(p.roles[0], {}, board, {}, 0x20, 241);
    for (unsigned i=0; i<9; ++i) for (unsigned lo=0; lo<256; ++lo)
        for (unsigned flags=0; flags<64; flags+=2) {
            for (auto *m : {&a,&b}) {
                m->setPc(start);
                m->setP(status(flags));
                m->reg.a = lo ^ i;
                m->reg.x = lo ^ 0x75;
                m->reg.y = lo ^ 0x89;
                m->memory[formal] = i;
                m->memory[state] = lo;
                m->memory[state+1] = lo ^ flags;
            }
            bool pending = false;
            if (!guard(pending)) return 5;
        }
    std::printf("{\"status\":\"green\",\"cases\":%llu,\"decimal\":%llu}\n",
                (unsigned long long)binaryInlines, (unsigned long long)coldInlines);
    return 0;
}
