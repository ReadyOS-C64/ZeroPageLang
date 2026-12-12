// One paired window ends at the first value load, before any volatile store.
auto selectByte = [&]() {
    if (a.reg.pc != start || b.reg.pc != start || a.cpu() != b.cpu())
        return report(__LINE__);
    const unsigned low = a.reg.a, oldY = a.reg.y, value = a.memory[selector];
    const unsigned arm = a.memory[mask] & 1;
    const unsigned reload = arm ? 23 : 61, end = arm ? 38 : 75;
    const auto ca = a.clock, cb = b.clock;
    unsigned count = 0;
    while (a.reg.pc != start + end) {
        const unsigned off = a.reg.pc - start;
        if (++count > 20 || off >= end || a.reg.pc != b.reg.pc + (off > reload ? 3 : 0))
            return report(__LINE__);
        if (off == reload) {
            if (!a.step() || a.op != 0xad || a.reads.size() != 1 ||
                a.reads[0].at != a.word(start+1) || a.reads[0].value != low ||
                a.reg.a != b.reg.a || !a.writes.empty() || a.hw || !a.io.empty())
                return report(__LINE__);
            continue;
        }
        if (a.reg.pc == p.inlineAt[0] || a.reg.pc == p.inlineEnd[0])
            if (!cut(p.roles[3])) return report(__LINE__);
        if (!a.step() || !b.step() || a.hw || b.hw || !a.io.empty() || !b.io.empty() ||
            a.writes != b.writes || a.reads != b.reads ||
            a.reg.x != b.reg.x || a.reg.sp != b.reg.sp)
            return report(__LINE__);
        if (off == 21 && a.reg.pc != start + reload) return report(__LINE__);
        if (off >= 6 && off < reload) {
            if (a.reg.a != value || b.reg.a != low || b.reg.y != value || a.reg.y != oldY)
                return report(__LINE__);
        } else if (a.reg.a != b.reg.a) return report(__LINE__);
        // Only CLC can see different N/Z before ADC redefines both.
        if ((a.getP() ^ b.getP()) & (a.op == 0x18 ? 0x7d : 0xff))
            return report(__LINE__);
    }
    if (b.reg.pc != a.reg.pc-3 || a.cpu() != b.cpu() || a.reg.y ||
        a.clock-ca != b.clock-cb+4) return report(__LINE__);
    ++binaryInlines;
    coldInlines += !!(a.getP() & 8);
    return true;
};
if (mode == "grid") {
    for (auto *m : {&a,&b}) m->resetRun(p.roles[0], {}, board, {}, 0x20, 241);
    for (unsigned arm=0; arm<2; ++arm) for (unsigned lo=0; lo<256; ++lo)
        for (unsigned flags=0; flags<64; ++flags) {
            for (auto *m : {&a,&b}) {
                m->setPc(start);
                m->setP(status(flags));
                m->reg.a = lo;
                m->reg.x = lo ^ flags;
                m->reg.y = lo ^ 0x89;
                m->memory[selector] = lo ^ 0xc7;
                m->memory[mask] = (lo & 0xfe) | arm;
                m->memory[mask+1] = flags;
            }
            if (!selectByte()) return 5;
        }
    std::printf("{\"status\":\"green\",\"cases\":%llu,\"decimal\":%llu}\n",
                (unsigned long long)binaryInlines, (unsigned long long)coldInlines);
    return 0;
}
