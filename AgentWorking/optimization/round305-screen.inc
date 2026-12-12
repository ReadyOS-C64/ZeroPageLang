// Compare one real binary cell. The first pointer low store now precedes
// the seed mask update. Validate its address and payload separately.
if (a.reg.pc==start) {
    if (!equal() || b.reg.pc!=stop || a.reg.y || (a.getP()&8)) return report(__LINE__);
    const unsigned base=a.reg.a+256*a.reg.x;
    const auto ca=a.clock,cb=b.clock;
    constexpr unsigned offsets[]={0,1,2,40,41,42,80,81,82};
    for (unsigned y=0;y<9;++y) {
        const unsigned offset=base+offsets[y];
        if (offset>=1024) return report(__LINE__);
        std::vector<Event> stores[2],loads[2],bus[2];
        const auto &params=p.functions[p.roles[3]].params;
        std::vector<unsigned> formals[2];
        for (Machine *m:{&a,&b}) {
            const unsigned phase=m->phase;
            unsigned seedWrites=0,displayWrites=0,ins=0,cuts=0;
            const auto sp=m->reg.sp;
            do {
                const unsigned pc=m->reg.pc;
                const unsigned entry=y ? 0x90b : (phase?0x950:0x94e);
                const unsigned done=!y && phase ? 0x910:0x90e;
                if (pc==entry || pc==done) {
                    if (pc!=(cuts==0?entry:done) || m->memory[pixel]!=y) return report(__LINE__);
                    for (auto param:params) for (unsigned j=0;j<param[2];++j) {
                        formals[phase].push_back(m->memory[param[phase]+j]);
                        ++m->formalBytes;
                    }
                    ++m->sourceCuts;
                    m->seen|=uint64_t(1)<<p.roles[3];
                    ++cuts;
                }
                if (++ins>60 || pc<0x8e1 || pc>=0x964 || m->memory[pc]==0x20 ||
                    m->memory[pc]==0x60 || !m->step() || m->hw || m->reg.sp!=sp)
                    return report(__LINE__);
                if (!y && pc==(phase?0x946:0x90e)) {
                    if (m->writes.size()!=1 || m->writes[0].at!=0xfb ||
                        m->writes[0].value!=(base&255)) return report(__LINE__);
                    ++seedWrites;
                } else for (auto e:m->writes) stores[phase].push_back(e);
                for (auto e:m->reads) loads[phase].push_back(e);
                for (auto e:m->io) bus[phase].push_back(e);
                if (m->op==0x91) {
                    const unsigned addr=(displayWrites?0xd800:0x400)+offset;
                    if (m->reg.y || m->word(0xfb)!=addr || m->writes.size()!=1 ||
                        m->writes[0].at!=addr || m->io.size()!=1 || m->io[0].at!=addr)
                        return report(__LINE__);
                    ++displayWrites;
                }
            } while (m->reg.pc!=0x900 && m->reg.pc!=0x8e1);
            if (cuts!=2 || displayWrites!=2 || seedWrites!=unsigned(!y) ||
                m->reg.pc!=(y==8?0x8e1:0x900) || m->reg.y!=y+1 ||
                m->reg.x!=(offset>>8)+(phase && y<8 ? 4:0)) return report(__LINE__);
        }
        if (stores[0]!=stores[1] || loads[0]!=loads[1] || bus[0]!=bus[1] ||
            a.reg.sp!=b.reg.sp || formals[0]!=formals[1] ||
            (y<8 && (a.getP()!=b.getP() || a.reg.a!=b.reg.a)))
            return report(__LINE__);
        // CPY #9 sets Z. TAX instead sets Z iff the restored high
        // byte is zero. The first shared DEY overwrites both N and Z.
        if (y==8 && (b.reg.a!=b.reg.x || !(a.getP()&2) ||
            b.getP()!=((a.getP()&~2u)|(b.reg.x?0:2)))) return report(__LINE__);
        coldInlines+=2;
        removedPayload+=y && ((base+offsets[y-1])>>8)!=(offset>>8);
    }
    // A is dead until the original LDA from the low pointer. Check every
    // intervening instruction, register, store and flag through that load.
    for (unsigned i=0;i<7;++i) {
        if (!a.step() || !b.step() || a.reg.pc!=b.reg.pc || a.reg.x!=b.reg.x ||
            a.reg.y!=b.reg.y || a.reg.sp!=b.reg.sp || a.getP()!=b.getP() ||
            a.writes!=b.writes || a.reads!=b.reads || a.io!=b.io) return report(__LINE__);
    }
    if (a.op!=0xa5 || !equal() || a.clock-ca!=b.clock-cb+40) return report(__LINE__);
    ++binaryInlines;
    continue;
}
