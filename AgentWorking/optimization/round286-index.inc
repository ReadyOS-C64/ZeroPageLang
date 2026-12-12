// The real decimal call, including its entry and return state, runs in
// normal lockstep. Only its three-instruction continuation is reordered.
auto forward = [&]() {
    const unsigned pivot = stop-18;
    const bool decimal = a.reg.pc == pivot;
    if (a.reg.pc != b.reg.pc || a.cpu() != b.cpu() ||
        decimal != bool(a.getP() & 8)) return report(__LINE__);
    const auto ca = a.clock, cb = b.clock;
    auto step = [](Machine &m) {
        return m.identity(m.reg.pc) && m.step() && m.io.empty() && !m.hw;
    };
    auto reload = [&](Machine &m) {
        return step(m) && m.op == 0xac && m.reads.size() == 1 &&
               m.reads[0].at == capture && m.reads[0].value == m.reg.y &&
               m.writes.empty();
    };
    if (decimal) {
        if (!reload(b)) return report(__LINE__);
        ++coldInlines;
    } else {
        const unsigned index = a.memory[capture];
        if (a.reg.pc != start || (a.getP() & 1) || index >= 9 ||
            a.memory[formal] != index || b.memory[formal] != index ||
            b.memory[capture] != index) return report(__LINE__);
        unsigned count = 0;
        while (a.reg.pc != pivot) {
            const unsigned off = a.reg.pc - start;
            if (off >= 54 || ++count > 16 || a.reg.pc != b.reg.pc ||
                !step(a) || !step(b) || a.reads != b.reads || a.writes != b.writes ||
                a.reg.a != b.reg.a || a.reg.sp != b.reg.sp || a.getP() != b.getP())
                return report(__LINE__);
            const unsigned expected = off == 6 ? 0xac : off == 11 ? 0xb9 : a.op;
            if (b.op != expected || (off >= 6 && b.reg.y != index))
                return report(__LINE__);
            for (auto e : a.writes)
                if (e.at != state && e.at != state+1) return report(__LINE__);
        }
        if (b.reg.pc != pivot+3 || a.reg.x != b.reg.x) return report(__LINE__);
        ++removedPayload;
    }
    for (unsigned i=0; i<2; ++i) {
        if (!step(a) || !step(b) || a.op != (i ? 0x8e : 0x8d) || b.op != a.op ||
            a.writes != b.writes || a.writes.size() != 1 || a.writes[0].at != output+i ||
            !a.reads.empty() || !b.reads.empty()) return report(__LINE__);
    }
    if (!reload(a) || a.reg.y != b.reg.y || a.reg.pc != b.reg.pc)
        return report(__LINE__);
    // The binary paths may disagree only in N/Z until the actual LSR.
    const uint64_t allowed = decimal ? 0 : uint64_t(0x82) << 24;
    for (unsigned i=0; i<3; ++i) {
        if ((a.cpu() ^ b.cpu()) & ~allowed) return report(__LINE__);
        if (i == 2 && (a.reg.pc != p.inlineAt[0] || b.reg.pc != p.inlineAt[1] ||
                       !cut(p.roles[3]))) return report(__LINE__);
        if (!step(a) || !step(b) || a.op != (i == 2 ? 0x4e : 0x8c) ||
            b.op != a.op || a.writes != b.writes || a.reads != b.reads)
            return report(__LINE__);
    }
    if (a.reg.pc != stop || b.reg.pc != stop || a.cpu() != b.cpu() ||
        a.clock-ca != b.clock-cb+(decimal ? 0 : 4)) return report(__LINE__);
    ++binaryInlines;
    return true;
};
if (mode == "grid") {
    for (auto *m : {&a,&b}) m->resetRun(p.roles[0], {}, board, {}, 0x20, 241);
    for (unsigned i=0; i<9; ++i) for (unsigned lo=0; lo<256; ++lo)
        for (unsigned bits=0; bits<64; bits+=2) {
            for (auto *m : {&a,&b}) {
                m->setPc((bits & 8) ? stop-18 : start);
                m->setP(status(bits));
                m->reg.a = lo;
                m->reg.x = lo ^ bits;
                m->reg.y = lo ^ 0xa5;
                m->memory[capture] = m->memory[formal] = i;
                m->memory[state] = lo;
                m->memory[state+1] = lo ^ 0xf0;
            }
            if (!forward()) return 5;
        }
    std::printf("{\"status\":\"green\",\"cases\":%llu,\"decimal\":%llu}\n",
                (unsigned long long)binaryInlines, (unsigned long long)coldInlines);
    return 0;
}
