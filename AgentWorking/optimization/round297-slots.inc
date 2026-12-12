// At the capture store, both programs have the next byte in A. Run
// the two schedules through the first load of the array read recipe.
// Only the baseline may reread the captured low byte.
if (a.reg.pc==start) {
    if (!equal() || b.reg.pc!=start || a.reg.a>=9) return report(__LINE__);
    const unsigned value=a.reg.a;
    const auto ca=a.clock,cb=b.clock;
    std::vector<Event> writes[2],reads[2];
    for (Machine *m:{&a,&b}) {
        unsigned reloads=0;
        const unsigned end=stop-3*m->phase;
        while (m->reg.pc!=end) {
            const auto pc=m->reg.pc;
            if (pc<start || pc>=end || !m->step() || m->reg.pc<=pc || !m->io.empty())
                return report(__LINE__);
            for (auto x:m->writes) writes[m->phase].push_back(x);
            for (auto x:m->reads) {
                if (pc==start+24 && m->phase==0) {
                    if (x.at!=capture || x.value!=value) return report(__LINE__);
                    ++reloads;
                } else reads[m->phase].push_back(x);
            }
        }
        if (reloads!=1-m->phase || m->reg.y!=value || m->memory[capture]!=value)
            return report(__LINE__);
    }
    if (!equal() || writes[0]!=writes[1] || reads[0]!=reads[1] ||
        reads[0].size()!=1 || writes[0].size()!=6 ||
        a.clock-ca!=b.clock-cb+4) return report(__LINE__);
    ++binaryInlines;
    continue;
}
// Validate both concrete return words, including the final suspended
// GETIN. Their low and high bytes may differ only at these call sites.
if (a.reg.pc==0xffe4) {
    const unsigned left=a.stack(a.reg.sp),right=b.stack(b.reg.sp);
    if (!equal() || (left!=keysOld+2 && left!=keysOld+12) ||
        right!=keysNew+left-keysOld || a.returns.empty() || b.returns.empty() ||
        a.returns.back().pc!=left || b.returns.back().pc!=right) return report(__LINE__);
    ++coldInlines;
    removedPayload+=left!=right;
}
