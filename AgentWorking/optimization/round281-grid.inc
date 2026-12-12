// Independent exhaustive check at the actual application PCs. Vary every
// 16-bit cache value, both carries and the other binary arithmetic flags.
if (mode == "grid") {
    unsigned cases = 0;
    for (auto *m : {&a, &b}) m->resetRun(p.roles[0], {}, board, {}, 0x20, 241);
    for (unsigned word = 0; word < 65536; ++word) {
        for (unsigned flags = 0; flags < 64; ++flags) {
            if (flags & 8) continue;
            unsigned expected = (word + ((flags & 1) << 8)) & 65535;
            for (auto *m : {&a, &b}) {
                m->setPc(start);
                m->setP(status(flags));
                m->reg.a = m->memory[state] = word & 255;
                m->memory[state + 1] = word >> 8;
                m->reg.x = 0x73;
                m->reg.y = 0xaa;
                auto clock = m->clock;
                unsigned writes = 0, n = 0;
                while (m->reg.pc != stop) {
                    if (++n > 6 || !m->step() || m->hw || !m->io.empty()) return 5;
                    for (auto e : m->writes) {
                        if (e.at != state + 1 || e.value != expected >> 8) return 5;
                        ++writes;
                    }
                }
                if (writes != 1 || m->word(state) != expected ||
                    m->reg.a != (expected & 255) || m->reg.x != expected >> 8 ||
                    m->reg.y != 0xaa || m->reg.sp != 241 ||
                    ((m->getP() ^ status(flags)) & 0x0c) ||
                    m->clock - clock != (m->phase ? 14 + (flags & 1) : 19)) return 5;
            }
            ++cases;
        }
    }
    std::printf("{\"status\":\"green\",\"cases\":%u}\n", cases);
    return 0;
}
