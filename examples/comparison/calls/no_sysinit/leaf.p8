%option no_sysinit
%zeropage basicsafe

main {
    sub start() { benchmark() }
    sub workload_step(uword state, uword input) -> uword {
        uword adjusted = input + $8100
        return state + adjusted
    }
    sub workload_run(uword seed, ubyte count) -> uword {
        uword state = seed
        uword i = 0
        while (i < count) { state = workload_step(state, i + 3) i += 1 }
        return state
    }
    sub benchmark() {
        uword seed = peekw($c100)
        ubyte count = peek($c102)
        pokew($c110, workload_run(seed, count))
    }
}
