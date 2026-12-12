// Each window stops before a real JSR, at the next common instruction,
// or at the shared loop exit. A real JSR/RTS is always checked in lockstep.
const unsigned boardStart = p.functions[p.roles[1]].pc[0];
const unsigned pc = a.reg.pc;
if (pc == boardStart || pc == oldTop || pc == leaf-24 || pc == staged-12) {
    const bool board = pc==boardStart || pc==oldTop;
    const bool first = pc==boardStart;
    const unsigned join = board ? call : pc==leaf-24 ? leaf : staged;
    if (!equal() || b.reg.pc!=(pc==oldTop ? oldTop+18 : pc) ||
        (first && !cut(p.roles[1]))) return report(__LINE__);
    struct Trace { std::vector<Event> reads,writes; };
    auto run = [&](Machine &m, Trace &trace) {
        for (unsigned steps=0; steps<64; ++steps) {
            if (m.reg.pc==join || (board && m.reg.pc==done)) return true;
            const unsigned op=m.memory[m.reg.pc];
            if (op==0x20 || op==0x60 || !m.step() || !m.io.empty()) return false;
            for (auto x:m.reads) {
                if (!board && ((pc==leaf-24 && (x.at==arg0 || x.at==arg1)) ||
                               (pc==staged-12 && (x.at==value0 || x.at==value1)))) continue;
                if (first && x.at==cursor && m.pc<oldTop+18 && m.phase==1) continue;
                trace.reads.push_back(x);
            }
            for (auto x:m.writes) {
                if (board && ((x.at>=screen && x.at<screen+4) || x.at==selected)) continue;
                if (pc==leaf-24 && (x.at==formal0 || x.at==formal1)) continue;
                if (pc==staged-12 && (x.at==arg0 || x.at==arg1)) continue;
                trace.writes.push_back(x);
            }
        }
        return false;
    };
    Trace oldTrace, newTrace;
    const auto ca=a.clock, cb=b.clock;
    if (!run(a,oldTrace) || !run(b,newTrace) || !equal() || a.reg.pc!=b.reg.pc ||
        oldTrace.reads!=newTrace.reads || oldTrace.writes!=newTrace.writes ||
        std::memcmp(a.memory,b.memory,256)) return report(__LINE__);
    for (const auto &obj:p.objects)
        if (std::memcmp(a.memory+obj.at[0],b.memory+obj.at[1],obj.size)) return report(__LINE__);
    const long long saved=static_cast<long long>(a.clock-ca)-static_cast<long long>(b.clock-cb);
    if (board) {
        if (saved!=(first || a.reg.pc==done ? 0 : 24)) return report(__LINE__);
        binaryInlines+=first;
        coldInlines+=saved;
    } else {
        if (saved!=(pc==leaf-24 ? 5 : 13)) return report(__LINE__);
        removedPayload+=saved;
    }
    continue;
}
