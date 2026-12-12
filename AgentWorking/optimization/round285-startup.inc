// Check published writes in order. Only repeated identical temporary
// writes, after the corresponding real first write, may disappear.
auto initialize = [&]() {
    if (a.reg.pc != start || b.reg.pc != start || a.cpu() != b.cpu())
        return report(__LINE__);
    if (!cut(p.roles[0])) return report(__LINE__);
    struct Trace { std::vector<Event> writes; unsigned repeats = 0; };
    auto run = [&](Machine &m, Trace &trace) {
        const auto begin = m.clock;
        unsigned count = 0;
        unsigned seen[2] = {};
        while (m.reg.pc != stop) {
            if (m.reg.pc < start || m.reg.pc >= stop || ++count > 200 ||
                !m.step() || !m.reads.empty() || !m.io.empty() || m.hw)
                return report(__LINE__);
            for (const auto &e : m.writes) {
                if (e.kind) return report(__LINE__);
                if (e.at == temp || e.at == temp+1) {
                    if (e.value) return report(__LINE__);
                    if (++seen[e.at-temp] > 1) {
                        ++trace.repeats;
                        continue;
                    }
                }
                trace.writes.push_back(e);
            }
        }
        const unsigned n = m.phase ? 1 : 20;
        return seen[0] == n && seen[1] == n && trace.writes.size() == 66 &&
               m.clock - begin == (m.phase ? 279 : 584);
    };
    Trace old, now;
    if (!run(a,old) || !run(b,now) || old.writes != now.writes ||
        old.repeats != 38 || now.repeats || a.cpu() != b.cpu() ||
        std::memcmp(a.memory+game,b.memory+game,64) ||
        std::memcmp(a.memory+temp,b.memory+temp,2)) return report(__LINE__);
    ++binaryInlines;
    coldInlines += !!(a.getP() & 8);
    removedPayload += old.repeats;
    return true;
};
if (mode == "grid") {
    for (unsigned bits=0; bits<64; ++bits) for (unsigned seed=0; seed<256; ++seed) {
        for (auto *m : {&a,&b}) {
            m->resetRun(p.roles[0], {}, board, {}, status(bits), seed);
            m->setPc(start);
            m->reg.a = seed;
            m->reg.x = seed ^ 0xd7;
            m->reg.y = seed ^ 0x3e;
            for (unsigned j=0; j<64; ++j) m->memory[game+j] = seed + j*17;
            m->memory[temp] = seed;
            m->memory[temp+1] = seed ^ 0xff;
        }
        if (!initialize()) return 5;
    }
    std::printf("{\"status\":\"green\",\"cases\":%llu,\"decimal\":%llu}\n",
                (unsigned long long)binaryInlines, (unsigned long long)coldInlines);
    return 0;
}
