// Enter at the first STA of the real loop body. Rejoin immediately after
// LDA #9, which defines N/Z on both paths before the decimal check.
auto capture = [&]() {
    if (a.cpu() != b.cpu() || a.reg.pc != start || b.reg.pc != start)
        return report(__LINE__);
    const unsigned value = a.reg.a;
    auto execute = [&](Machine &m) {
        const auto clock = m.clock;
        auto initial = m.cpu();
        const unsigned steps = 4 - m.phase;
        for (unsigned i = 0; i < steps; ++i) {
            const bool reload = !m.phase && i == 1;
            const bool load = i == steps - 1;
            if (!m.step() || !m.io.empty() || m.hw) return false;
            if (reload) {
                if (m.op != 0xad || m.reads.size() != 1 ||
                    m.reads[0].at != state || m.reads[0].value != value ||
                    !m.writes.empty()) return false;
            } else if (load) {
                if (m.op != 0xa9 || m.reg.a != 9 ||
                    !m.reads.empty() || !m.writes.empty()) return false;
            } else {
                if (m.op != 0x8d || m.writes.size() != 1 || !m.reads.empty() ||
                    m.writes[0].at != (i ? formal : state) || m.writes[0].value != value)
                    return false;
            }
            if ((m.cpu() ^ initial) & ~((uint64_t(0x82) << 24) | (load ? 255 : 0))) return false;
        }
        return m.reg.pc == stop - 3 * m.phase && m.memory[state] == value &&
               m.memory[formal] == value && m.clock - clock == 14 - 4 * m.phase;
    };
    if (!execute(a) || !execute(b) || a.cpu() != b.cpu()) return report(__LINE__);
    ++binaryInlines;
    coldInlines += (a.getP() & 8) != 0;
    return true;
};
if (mode == "grid") {
    for (auto *m : {&a, &b}) m->resetRun(p.roles[0], {}, board, {}, 0x20, 241);
    for (unsigned value = 0; value < 256; ++value) {
        for (unsigned flags = 0; flags < 64; ++flags) {
            for (auto *m : {&a, &b}) {
                m->setPc(start);
                m->setP(status(flags));
                m->reg.a = value;
                m->reg.x = value ^ 0x75;
                m->reg.y = value ^ 0x89;
                m->memory[state] = ~value;
                m->memory[formal] = ~value;
            }
            if (!capture()) return 5;
        }
    }
    std::printf("{\"status\":\"green\",\"cases\":%llu}\n", (unsigned long long)binaryInlines);
    return 0;
}
