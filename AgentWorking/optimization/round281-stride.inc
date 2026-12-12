// Compare the binary high-byte update through its common JMP destination.
// start is the LDA/LDX, stop the first store of the caller's result.
if (a.reg.pc == start) {
    if (!equal() || b.reg.pc != start || (a.getP() & 8) || pendingFlags)
        return report(__LINE__);
    const unsigned carry = a.getP() & 1;
    const unsigned low = a.reg.a;
    const unsigned high = a.memory[state + 1];
    if (a.memory[state] != low || b.memory[state] != low ||
        b.memory[state + 1] != high) return report(__LINE__);
    auto runStride = [&](Machine &m) {
        const auto initialClock = m.clock;
        unsigned reads = 0, writes = 0, n = 0;
        while (m.reg.pc != stop) {
            if (++n > 6 || m.reg.pc < start || m.reg.pc >= start + 15 ||
                !m.step() || !m.io.empty() || m.hw) return false;
            for (auto e : m.reads) {
                if (e.kind || e.at != state + (reads == 0) ||
                    e.value != (reads == 0 ? high : low)) return false;
                ++reads;
            }
            for (auto e : m.writes) {
                if (reads != 1 || e.kind || e.at != state + 1 ||
                    e.value != ((high + carry) & 255)) return false;
                ++writes;
            }
        }
        const unsigned expected = m.phase ? 14 + carry : 19;
        return reads == 2 - m.phase && writes == 1 &&
               m.reg.a == low && m.reg.x == ((high + carry) & 255) &&
               m.clock - initialClock == expected;
    };
    if (!runStride(a) || !runStride(b)) return report(__LINE__);
    pendingFlags = 0xc3;
    if (!equal()) return report(__LINE__);
    ++binaryInlines;
    coldInlines += carry;
    continue;
}
