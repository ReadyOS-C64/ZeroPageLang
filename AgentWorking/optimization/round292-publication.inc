// At the binary seed X:A holds the offset. Follow the real instructions
// between successive leaf boundaries, including both paths through the
// display writes. Only the explicitly deferred RAM traffic may differ.
if (a.reg.pc == start) {
    if (!equal() || b.reg.pc != 0x908 || a.reg.y || (a.getP() & 8))
        return report(__LINE__);
    const auto ca = a.clock, cb = b.clock;
    auto deferred = [&](unsigned addr) {
        return std::find(slots.begin(), slots.end(), addr) != slots.end();
    };
    std::vector<Event> reads[2], writes[2], io[2];
    unsigned stores[2] = {};
    unsigned previousLow = 0;
    auto advance = [&](Machine &m, unsigned target) {
        const auto side = m.phase;
        for (unsigned i = 0; m.reg.pc != target; ++i) {
            if (i >= 60 || m.reg.pc < (side ? 0x8e1 : 0x900) ||
                m.reg.pc >= (side ? 0x94e : 0x964) || !m.step()) return false;
            for (auto event : m.reads) {
                if (side && m.pc == 0x903 && event.at == 0xfb) {
                    if (event.value != previousLow) return false;
                } else if (side && m.pc == 0x8f1 && event.at == 0xfb) {
                    if (event.value != a.memory[slots[0]]) return false;
                } else if (side && m.pc == 0x940 && event.at == pixel) {
                    if (event.value != m.memory[pixel]) return false;
                } else if (!deferred(event.at)) reads[side].push_back(event);
            }
            for (auto event : m.writes) {
                if (deferred(event.at)) ++stores[side];
                else writes[side].push_back(event);
            }
            for (auto event : m.io) io[side].push_back(event);
        }
        return true;
    };
    auto sync = [&](unsigned left, unsigned right) {
        if (!advance(a,left) || !advance(b,right) || a.cpu()!=b.cpu() ||
            reads[0]!=reads[1] || writes[0]!=writes[1] || io[0]!=io[1])
            return false;
        for (auto side : {0,1}) {
            reads[side].clear();
            writes[side].clear();
            io[side].clear();
        }
        return true;
    };
    for (unsigned i=0; i<9; ++i) {
        if (!sync(0x922,0x90b) || a.reg.y!=i || b.memory[pixel]!=i ||
            a.word(slots[0])!=(a.reg.a | unsigned(a.reg.x)<<8) ||
            !cut(p.roles[3]) || !sync(0x928,0x911) || !cut(p.roles[3]))
            return report(__LINE__);
        previousLow = a.reg.a;
    }
    if (!sync(stop,stop) || stores[1]!=slots.size() || stores[0]<=stores[1])
        return report(__LINE__);
    for (auto at : slots)
        if (a.memory[at]!=b.memory[at]) return report(__LINE__);
    if (a.word(0xfb)!=b.word(0xfb) || a.clock-ca<=b.clock-cb) return report(__LINE__);
    ++binaryInlines;
    coldInlines+=a.clock-ca;
    removedPayload+=b.clock-cb;
    continue;
}
