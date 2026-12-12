// Compare each ordered store. The replacement may transfer to a shared
// suffix once. Only the identified private save and reload are extra.
if (b.memory[b.reg.pc] == 0x8e && b.word(b.reg.pc + 1) == start) {
    const unsigned owner = a.owner(a.reg.pc), saved = a.reg.x;
    if (!equal() || owner < 25 || owner > 28 || !b.step() ||
        b.writes != std::vector<Event>{{start,saved,0,0,0}} ||
        !b.io.empty() || !b.reads.empty() || b.reg.x != saved)
        return report(__LINE__);
    const auto ca = a.clock, cb = b.clock - 4;
    bool restored = false, joined = false;
    for (unsigned i=0; !restored; ++i) {
        if (i > 256 || a.owner(a.reg.pc) != owner || b.owner(b.reg.pc) != owner ||
            !a.step() || a.op != 0xa9 || !a.writes.empty() || !a.reads.empty() ||
            !a.io.empty() || !a.step() || a.op != 0x8d || a.writes.size() != 1 ||
            !a.reads.empty()) return report(__LINE__);
        const auto addr = a.writes[0].at;
        if (!(addr >= 0x400 && addr < 0x800) && !(addr >= 0xd800 && addr < 0xdc00))
            return report(__LINE__);
        for (unsigned j=0;;++j) {
            if (j > 4 || b.owner(b.reg.pc) != owner || !b.step()) return report(__LINE__);
            if (b.op == 0x8d || b.op == 0x8e) {
                if (a.writes != b.writes || a.io != b.io || !b.reads.empty()) return report(__LINE__);
                ++removedPayload;
                break;
            }
            if (!b.writes.empty() || !b.io.empty()) return report(__LINE__);
            if (b.op == 0xae) {
                if (restored || b.reads != std::vector<Event>{{start,saved,0,0,0}} ||
                    b.reg.x != saved) return report(__LINE__);
                restored = true;
            } else {
                if (!b.reads.empty()) return report(__LINE__);
                if (b.op == 0x4c) {
                    if (joined) return report(__LINE__);
                    joined = true;
                    ++coldInlines;
                } else if (b.op != 0xa9 && b.op != 0xa2) return report(__LINE__);
            }
        }
    }
    if (a.cpu() != b.cpu() || a.clock - ca < b.clock - cb)
        return report(__LINE__);
    ++binaryInlines;
    continue;
}
// One of two shared returns may fall through instead of jumping.
if (a.owner(a.reg.pc) >= 25 && a.owner(a.reg.pc) <= 28 &&
    a.owner(a.reg.pc) == b.owner(b.reg.pc) &&
    a.memory[a.reg.pc] != b.memory[b.reg.pc]) {
    Machine &jump = a.memory[a.reg.pc] == 0x4c ? a : b;
    if (jump.memory[jump.reg.pc] != 0x4c || !jump.step() ||
        !jump.writes.empty() || !jump.io.empty() || !jump.reads.empty() ||
        a.memory[a.reg.pc] != 0x60 || b.memory[b.reg.pc] != 0x60)
        return report(__LINE__);
}
