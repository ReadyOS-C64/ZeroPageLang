// At the start of the mask update Y is the current pixel. The seed
// performs both shifts and jumps to the shared suffix. Later iterations
// omit exactly one read/modify/write of a byte already equal to zero.
if (a.reg.pc == 0x908) {
    const bool seed = a.reg.y == 0;
    if (!equal() || b.reg.pc != (seed ? 0x94b : 0x908) ||
        a.reg.y >= 9 || (a.getP() & 8) || a.memory[start] > unsigned(seed) ||
        a.memory[start] != b.memory[start]) return report(__LINE__);
    const auto ca = a.clock, cb = b.clock;
    if (!a.step() || !b.step() || !pairedWrites() || !a.reads.empty() ||
        !b.reads.empty() || a.cpu()!=b.cpu() || !cut(p.roles[3])) return report(__LINE__);
    if (!a.step() || a.memory[start] != 0 || a.reads.size()!=1 ||
        a.reads[0].at!=start || a.writes.empty()) return report(__LINE__);
    if (seed) {
        if (!b.step() || !pairedWrites() || a.reads!=b.reads || a.cpu()!=b.cpu())
            return report(__LINE__);
    } else {
        for (auto w : a.writes) if (w.at!=start || w.value!=0) return report(__LINE__);
    }
    if (!a.step() || !b.step() || !pairedWrites() || a.reads!=b.reads ||
        a.cpu()!=b.cpu() || a.memory[start]!=b.memory[start]) return report(__LINE__);
    if (seed && (!b.step() || !b.reads.empty() || !b.writes.empty())) return report(__LINE__);
    if (a.reg.pc!=0x911 || b.reg.pc!=0x90e || !equal() ||
        a.clock-ca!=16 || b.clock-cb!=(seed ? 19 : 10))
        return report(__LINE__);
    binaryInlines += seed;
    coldInlines += a.clock-ca;
    removedPayload += b.clock-cb;
    continue;
}
