%option no_sysinit
%zeropage basicsafe

main {
    sub start() { benchmark() }
    sub workload_charge(uword total, ubyte sample) -> uword {
        if (sample < 64) { return total + 3 }
        if (sample < 160) { return total + $0100 }
        return total + $0200
    }
    sub workload_run(uword seed, ubyte first, ubyte count) -> uword {
        uword total = seed
        ubyte sample = first
        ubyte i = 0
        while (i < count) { total = workload_charge(total, sample) sample += 9 i += 1 }
        return total
    }
    sub benchmark() {
        uword seed = peekw($c100)
        ubyte sample = peek($c102)
        ubyte count = peek($c103)
        pokew($c110, workload_run(seed, sample, count))
    }
}
