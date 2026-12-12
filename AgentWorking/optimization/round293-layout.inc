// The compare moved past the common stores. Match both machines at
// the first replacement of A on the selected arm. Compare real reads,
// ordered writes and I/O, including the private save, across this span.
if (a.reg.pc == start) {
    if (b.reg.pc != start || !equal() || !cut(25)) return report(__LINE__);
    const auto ca = a.clock, cb = b.clock;
    const bool first = a.memory[a.word(start+1)] == 1;
    const unsigned oldEnd = start + (first ? 63 : 119);
    const unsigned newEnd = start + (first ? 60 : 71);
    std::vector<Event> reads[2], writes[2], io[2];
    auto follow = [&](Machine &m, unsigned end) {
        const auto side = m.phase;
        for (unsigned n=0; m.reg.pc!=end; ++n) {
            if (n>=30 || m.reg.pc<start || m.reg.pc>=end || !m.step()) return false;
            for (auto event : m.reads) reads[side].push_back(event);
            for (auto event : m.writes) writes[side].push_back(event);
            for (auto event : m.io) io[side].push_back(event);
        }
        return true;
    };
    if (!follow(a,oldEnd) || !follow(b,newEnd) || !equal() ||
        reads[0]!=reads[1] || writes[0]!=writes[1] || io[0]!=io[1] ||
        writes[0].size()!=(first ? 13 : 11) ||
        a.clock-ca != b.clock-cb + (first ? 1 : 2)) return report(__LINE__);
    ++binaryInlines;
    coldInlines += first;
    removedPayload += writes[0].size();
    continue;
}
