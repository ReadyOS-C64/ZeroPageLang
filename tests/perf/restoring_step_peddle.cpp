// Shared Peddle instruction and stack auditor is supplied by the Python driver.
// R314 pairs the rotated loop at its header and exit. R315 compares the
// count in Y to the original counter and rejoins at the actual RTS.
// R316 also carries the high remainder in X and drops both temporary pushes.
// R317 normalizes the trip count once before the first shift.
// R323 rotates the quotient with carry from the comparison or subtraction.
// R324 packs the dividend and quotient, delaying one bit in C.
struct Loop {
    unsigned entry, top, done, bits, rem, q, d, counter, tmp, shift;
    bool run(Machine &m, bool compact, bool deferred, bool inX, bool packed=false) const {
        unsigned sp = m.reg.sp, v = m.word(bits), r = m.word(rem), quotient = m.word(q);
        if (inX) r = m.memory[rem] | (unsigned(m.reg.x)<<8);
        unsigned count = deferred ? m.reg.y : m.memory[counter], denominator = m.word(d);
        unsigned joined = ((r << 1) | (v >> 15)) & 65535;
        unsigned oldP = m.getP();
        unsigned hardware = 0;
        if (!count || (compact && !deferred && m.reg.a != count)) return false;
        for (unsigned step=0;; ++step) {
            if (step >= 120 || m.reg.pc<top || m.reg.pc>=done) return false;
            unsigned op = m.memory[m.reg.pc], addr = m.word(m.reg.pc+1);
            bool rmw = op==0x0e || op==0x2e || op==0xee;
            unsigned prior = m.memory[addr], carry = m.getP() & 1;
            if (!m.step() || !m.io.empty()) return false;
            if (rmw) {
                unsigned result = (op==0xee ? prior+1 : prior*2+(op==0x2e ? carry : 0)) & 255;
                if (m.writes.size()!=2 || m.writes[0].at!=m.canonical(addr) ||
                    m.writes[1].at!=m.canonical(addr) || m.writes[0].value!=prior ||
                    m.writes[1].value!=result) return false;
            }
            for (auto &e : m.writes) {
                if (e.at>=256 && e.at<512) {
                    if (hardware>=2 || e.at!=256+((sp-hardware)&255) ||
                        e.value!=(hardware ? joined>>8 : joined&254)) return false;
                    ++hardware;
                } else if (e.at!=m.canonical(counter) && e.at!=m.canonical(shift+1) &&
                           e.at!=m.canonical(tmp) && e.at!=m.canonical(tmp+1) &&
                           e.at!=m.canonical(bits) && e.at!=m.canonical(bits+1) &&
                           e.at!=m.canonical(rem) && e.at!=m.canonical(rem+1) &&
                           e.at!=m.canonical(q) && e.at!=m.canonical(q+1)) return false;
            }
            if (m.reg.pc==done || (m.reg.pc==top && (deferred || m.memory[counter]))) break;
        }
        bool exiting = m.reg.pc==done;
        unsigned left = deferred && !exiting ? m.reg.y : m.memory[counter];
        unsigned current = inX && !exiting ? m.memory[rem] | (unsigned(m.reg.x)<<8) : m.word(rem);
        if (hardware!=(inX ? 0 : 2) || m.reg.sp!=sp || m.word(bits)!=(packed ? v : ((v<<1)&65535)) ||
            exiting!=(left==0)) return false;
        // Outside decimal mode also check the unsigned recurrence directly.
        if (!packed && !(oldP&8)) {
            bool take = joined>=denominator;
            if (left!=count-1 || m.word(q)!=(((quotient<<1)|take)&65535) ||
                current!=(take ? joined-denominator : joined)) return false;
            if ((!deferred || exiting) && (m.word(tmp)!=(take ? denominator : joined&1) ||
                m.memory[shift+1]!=((quotient>>7)&255) || m.reg.y!=((quotient<<1)&255))) return false;
        }
        return true;
    }
};
int main(int argc, char **argv) {
    if (argc != 5) return 2;
    Plan p{};
    for (auto &map : p.instruction) map.fill(-1);
    for (auto &map : p.data) map.fill(-1);
    std::ifstream plan(argv[3]), cases(argv[4]);
    unsigned bench, n;
    bool deferred, inX, countdown, rotate, packed;
    Loop s[2];
    if (!(plan >> bench >> deferred >> inX >> countdown >> rotate >> packed)) return 4;
    for (auto &v : s) if (!(plan >> v.entry >> v.top >> v.done >> v.bits >> v.rem >> v.q >> v.d >> v.counter >> v.tmp >> v.shift)) return 4;
    if (!(plan >> n)) return 4;
    for (unsigned i = 0; i < n; ++i) {
        unsigned x, y;
        if (!(plan >> x >> y)) return 4;
        p.instructions.push_back({i,{x,y},0,1});
        if (x) p.instruction[0].at(x) = i;
        if (y) p.instruction[1].at(y) = i;
    }
    if (!(plan >> n)) return 4;
    for (unsigned i = 0; i < n; ++i) {
        Data d;
        if (!(plan >> d.at[0] >> d.at[1] >> d.size)) return 4;
        p.objects.push_back(d);
        for (unsigned j = 0; j < d.size; ++j)
            for (unsigned k : {0u,1u}) p.data[k].at(d.at[k]+j) = d.at[0]+j;
    }
    p.functions.resize(2);
    p.functions[1].pc[0] = p.functions[1].pc[1] = 0x80d;
    Machine a,b;
    a.p = b.p = &p;
    b.phase = 1;
    if (!a.load(argv[1]) || !b.load(argv[2])) return 4;
    uint64_t pairs=0, cuts=0, paired=0, oldCycles=0, newCycles=0;
    unsigned input, output, width, flags, sp;
    while (cases >> input >> output >> width >> flags >> sp) {
        for (auto *m : {&a,&b}) {
            m->resetRun(1, {}, {}, {}, flags, sp);
            m->setPc(0x80d);
            for (unsigned i = 0; i < 4; ++i) m->memory[0xc100+i] = input >> (8*i);
        }
        uint64_t start=0, ca=0, cb=0, visits=0;
        unsigned subtractions = 0;
        while (a.reg.pc != 0xce00) {
            if (a.clock > 1000000) return 5;
            if (a.reg.pc == bench) start = a.clock;
            if (packed && a.reg.pc == s[0].entry) {
                if (b.reg.pc!=s[1].entry || a.cpu()!=b.cpu()) return 5;
                for (auto *m : {&a,&b}) {
                    const Loop &l=s[m->phase];
                    for (unsigned i=0;m->reg.pc!=l.top;++i) {
                        if (i>=24 || !m->step() || !m->io.empty()) return 5;
                        for (auto &w : m->writes) {
                            unsigned at=w.at;
                            if (at!=s[0].bits && at!=s[0].bits+1 && at!=s[0].q && at!=s[0].q+1 &&
                                at!=s[0].rem && at!=s[0].rem+1) return 5;
                        }
                    }
                }
                const unsigned mask=(flags&8) ? 63 : 0;
                if (a.reg.x || b.reg.x || a.reg.y!=b.reg.y || b.reg.y!=(mask ? 10 : 16) ||
                    a.reg.sp!=b.reg.sp || b.getP()&1 || a.word(s[0].q) || a.word(s[0].rem) ||
                    b.memory[s[1].rem] || b.word(s[1].q)!=(a.word(s[0].bits)&~mask) ||
                    b.word(s[1].bits)!=((a.word(s[0].bits)&mask)<<10)) return 5;
            } else if (deferred && a.reg.pc == s[0].entry) {
                if (b.reg.pc!=s[1].entry || a.cpu()!=b.cpu() || !a.step() || !b.step()) return 5;
                if (rotate) {
                    for (unsigned i=0; i<4; ++i)
                        if (!a.step() || !b.step() || !a.writes.empty() || !b.writes.empty() ||
                            !a.io.empty() || !b.io.empty() || a.cpu()!=b.cpu()) return 5;
                    if (b.reg.y!=((flags&8) ? 10 : 16) || b.reg.x!=b.memory[s[1].rem+1]) return 5;
                } else if (countdown) {
                    if (!a.step()) return 5;
                    for (unsigned i=0;i<4;++i)
                        if (!b.step() || !b.writes.empty() || !b.io.empty()) return 5;
                    if (a.reg.y!=16 || b.reg.y!=((flags&8) ? 10 : 16) || a.reg.x!=b.reg.x ||
                        a.reg.x!=a.memory[s[0].rem+1] || b.reg.sp!=a.reg.sp) return 5;
                } else {
                    if (inX) {
                        if (!b.step() || b.reg.x!=a.memory[s[0].rem+1] || a.reg.y!=16) return 5;
                    } else if (!a.step() || a.memory[s[0].counter]!=16) return 5;
                    if (b.reg.y!=16) return 5;
                }
                if (a.reg.pc!=s[0].top || b.reg.pc!=s[1].top) return 5;
            }
            if (a.reg.pc == s[0].top) {
                // Require the V clear even if this particular input arrives
                // with V already clear and would hide its removal.
                if (countdown && b.memory[s[1].top]!=0xb8) return 5;
                if (b.reg.pc != s[1].top || !s[0].run(a,deferred,inX,countdown) ||
                    !s[1].run(b,true,deferred,inX,packed)) return 5;
                bool exit = a.reg.pc==s[0].done;
                if (packed && !exit) {
                    // Y more dividend bits remain. In decimal mode the low
                    // six source bits are already in their final location.
                    if (b.reg.y>16) return 5;
                    unsigned mask = (flags&8) ? (65535u<<(16-b.reg.y)) : 65535u;
                    unsigned q = a.word(s[0].q);
                    if (b.word(s[1].q)!=((a.word(s[0].bits)&mask)|(q>>1)) ||
                        (b.getP()&1)!=(q&1)) return 5;
                }
                if (rotate) subtractions += a.memory[s[0].q]&1;
                if (a.reg.sp!=b.reg.sp || ((a.getP()^b.getP())&0x4c) ||
                    exit!=(b.reg.pc==s[1].done)) return 5;
                if (deferred && !exit) {
                    if (inX) {
                        if (a.reg.y!=b.reg.y || (countdown ? a.reg.x : a.memory[s[0].rem+1])!=b.reg.x) return 5;
                    } else if (a.memory[s[0].counter]!=b.reg.y || a.reg.a!=b.reg.y) return 5;
                } else if (a.reg.y!=b.reg.y) return 5;
                // Only the additional register-carried bytes may differ
                // from the baseline. Rejoin with all bytes equal at RTS.
                for (auto &d : p.objects) for (unsigned j=0; j<d.size; ++j) {
                    unsigned at=d.at[0]+j;
                    if (packed && !exit && (at==s[0].bits || at==s[0].bits+1 ||
                        at==s[0].q || at==s[0].q+1 || at==s[0].rem+1)) continue;
                    if (inX && !countdown && !exit && at==s[0].rem+1) continue;
                    if (deferred && !inX && !exit && (at==s[0].counter || at==s[0].tmp ||
                        at==s[0].tmp+1 || at==s[0].shift+1)) continue;
                    if (a.memory[at]!=b.memory[d.at[1]+j]) return 5;
                }
                if (exit && deferred && a.cpu()!=b.cpu()) return 5;
                ++visits;
                if (!deferred && a.reg.pc==s[0].done) {
                    // LDX result-high, LDA result-low overwrite dead A/X and N/Z.
                    if (!a.step() || !b.step() || a.reads!=b.reads || !a.writes.empty() || !b.writes.empty() ||
                        !a.step() || !b.step() || a.reads!=b.reads || !a.writes.empty() || !b.writes.empty() ||
                        a.cpu()!=b.cpu()) return 5;
                }
                continue;
            }
            if (a.cpu()!=b.cpu()) return 5;
            if (a.identity(a.reg.pc) != b.identity(b.reg.pc) ||
                a.memory[a.reg.pc] != b.memory[b.reg.pc] || !a.step() || !b.step() ||
                a.cpu() != b.cpu() || a.writes != b.writes || a.reads != b.reads || a.io != b.io) return 5;
            ++paired;
            if (a.op == 0x60 && a.returns.size() == 1) {
                ca = a.clock-start;
                cb = b.clock-start;
            }
        }
        if (b.reg.pc != 0xce00 || !a.returns.empty() || !b.returns.empty() ||
            !start || !visits || (packed ? ca != cb + ((flags&8) ? 188 : 358) : rotate ? ca != cb + 6*subtractions : ca <= cb) || a.peak != b.peak+(inX && !countdown ? 2 : 0) || a.realCalls != b.realCalls) return 5;
        for (unsigned i=0; i<width; ++i)
            if (a.memory[0xc110+i] != ((output >> (8*i)) & 255)) return 5;
        for (auto &d : p.objects)
            if (std::memcmp(a.memory+d.at[0], b.memory+d.at[1], d.size)) return 5;
        ++pairs;
        cuts += visits;
        oldCycles += ca;
        newCycles += cb;
    }
    if (!pairs || !cases.eof()) return 4;
    for (auto v : {pairs, paired, cuts, oldCycles, newCycles, a.realCalls, a.payloadBytes})
        std::printf("%llu ", (unsigned long long)v);
    return 0;
}
