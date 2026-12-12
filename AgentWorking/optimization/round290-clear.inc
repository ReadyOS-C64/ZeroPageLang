// Both machines are at clearScreenLoop with the same caller return
// payload. Account for each of the 256 X values and all four writes.
if (a.reg.pc == start) {
    if (!equal() || b.reg.pc != start || a.reg.x || a.reg.a != 32) return report(__LINE__);
    const auto ca = a.clock, cb = b.clock;
    if (!b.step() || b.op != 0x4c || b.reg.pc != stop || !b.writes.empty() ||
        !b.io.empty() || !b.reads.empty() || a.cpu() != b.cpu()) return report(__LINE__);
    for (unsigned x = 0; x < 256; ++x) {
        if (a.reg.x != x || a.reg.pc != start || b.reg.pc != stop + (x % 8) * 13)
            return report(__LINE__);
        for (unsigned base : {0x400, 0x500, 0x600, 0x6e8}) {
            if (!a.step() || !b.step() || a.op != 0x9d || b.op != 0x9d ||
                a.writes.size() != 1 || a.writes[0] != Event{base+x,32,0,0,0} ||
                a.writes != b.writes || !a.io.empty() || !b.io.empty() ||
                !a.reads.empty() || !b.reads.empty() || a.cpu() != b.cpu())
                return report(__LINE__);
            ++removedPayload;
        }
        if (!a.step() || !b.step() || a.op != 0xe8 || b.op != 0xe8 ||
            a.cpu() != b.cpu() || !a.step() || a.op != 0xd0) return report(__LINE__);
        if ((x & 7) == 7 && (!b.step() || b.op != 0xd0)) return report(__LINE__);
        if (a.cpu() != b.cpu()) return report(__LINE__);
    }
    if (a.reg.pc != start+15 || b.reg.pc != stop+106 ||
        !a.step() || !b.step() || a.op != 0x60 || b.op != 0x60 ||
        !equal() || a.reg.pc != b.reg.pc || a.clock-ca != b.clock-cb+669)
        return report(__LINE__);
    ++binaryInlines;
    continue;
}
