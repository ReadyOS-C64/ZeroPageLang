// Built with the R279 instruction and hardware-stack auditor by
// scripts/verify_compact_fallthrough.py. Only old unconditional JMPs
// may advance without a paired instruction in the candidate.
int main(int argc, char **argv) {
    if (argc != 5) return 2;
    Plan p{};
    for (auto &map : p.instruction) map.fill(-1);
    for (auto &map : p.data) map.fill(-1);
    std::ifstream plan(argv[3]), cases(argv[4]);
    unsigned entry, bench, zp, base, n;
    if (!(plan >> entry >> bench >> zp >> base >> n)) return 4;
    std::array<unsigned,65536> skip{};
    for (unsigned i = 0; i < n; ++i) {
        unsigned x, y, target;
        if (!(plan >> x >> y >> target) || x >= 65536 || y >= 65536) return 4;
        p.instructions.push_back({i,{x,y},0,1});
        p.instruction[0][x] = i;
        if (target) skip[x] = target;
        else p.instruction[1][y] = i;
    }
    if (!(plan >> n)) return 4;
    for (unsigned i = 0; i < n; ++i) {
        Data d;
        if (!(plan >> d.at[0] >> d.at[1] >> d.size)) return 4;
        p.objects.push_back(d);
        for (unsigned j = 0; j < d.size; ++j)
            for (unsigned k : {0u,1u}) p.data[k].at(d.at[k]+j) = d.at[0]+j;
    }
    p.functions.resize(2); // Slot zero is the unused display hook.
    p.functions[1].pc[0] = p.functions[1].pc[1] = entry;
    Machine a, b;
    a.p = b.p = &p;
    b.phase = 1;
    if (!a.load(argv[1]) || !b.load(argv[2])) return 4;
    uint64_t count=0, paired=0, jumps=0, oldCycles=0, newCycles=0, faster=0;
    unsigned input, output, width, flags, sp;
    while (cases >> input >> output >> width >> flags >> sp) {
        for (auto *m : {&a,&b}) {
            m->resetRun(1, {}, {}, {}, flags, sp);
            m->setPc(entry);
            for (unsigned i = 0; i < 4; ++i) m->memory[0xc100+i] = input >> (8*i);
        }
        uint64_t start=0, endA=0, endB=0, skipped=0;
        while (a.reg.pc != 0xce00) {
            if (a.clock > 1000000 || a.cpu() != b.cpu()) return 5;
            if (unsigned target = skip[a.reg.pc]) {
                if (a.memory[a.reg.pc] != 0x4c || !a.step() || a.reg.pc != target ||
                    !a.writes.empty() || !a.reads.empty() || !a.io.empty()) return 5;
                ++skipped;
                continue;
            }
            if (a.reg.pc == bench) start = a.clock;
            if (a.identity(a.reg.pc) != b.identity(b.reg.pc) ||
                a.memory[a.reg.pc] != b.memory[b.reg.pc] || !a.step() || !b.step() ||
                a.cpu() != b.cpu() || a.writes != b.writes || a.reads != b.reads || a.io != b.io) {
                std::fprintf(stderr,"case %llu at %04x/%04x\n", (unsigned long long)count, a.pc, b.pc);
                return 5;
            }
            ++paired;
            if (a.op == 0x60 && a.returns.size() == 1) {
                endA = a.clock;
                endB = b.clock;
            }
        }
        if (b.reg.pc != 0xce00 || !a.returns.empty() || !b.returns.empty() ||
            !start || endB < start || endA < endB || endA-endB < 3*skipped ||
            a.peak != b.peak || a.realCalls != b.realCalls) return 5;
        for (unsigned i=0; i<width; ++i)
            if (a.memory[0xc110+i] != ((output >> (8*i)) & 255)) return 5;
        if (zp && (a.word(zp) != base || a.word(zp+2) != base)) return 5;
        for (auto &d : p.objects)
            if (std::memcmp(a.memory+d.at[0], b.memory+d.at[1], d.size)) return 5;
        ++count;
        faster += endA > endB;
        oldCycles += endA-start;
        newCycles += endB-start;
        jumps += skipped;
    }
    if (!count || !cases.eof() || !jumps) return 4;
    for (auto v : {count, paired, jumps, oldCycles, newCycles, faster, a.realCalls, a.payloadBytes})
        std::printf("%llu ", (unsigned long long)v);
    return 0;
}
