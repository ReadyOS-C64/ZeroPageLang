%option no_sysinit
%zeropage basicsafe

main {
    sub start() { benchmark() }
    sub workload_mix(uword word_value, uword salt) -> uword {
        uword adjusted = salt + $0305
        return word_value + adjusted
    }
    sub workload_update(uword state, uword input) -> uword {
        uword delta = input
        delta = delta + delta
        delta = delta + delta
        uword left = state + delta
        uword right = workload_mix(left, input)
        return right + left
    }
    sub workload_run(uword seed, ubyte count) -> uword {
        uword state = seed
        uword i = 0
        while (i < count) { state = workload_update(state, i) i += 1 }
        return state
    }
    sub benchmark() {
        uword seed = peekw($c100)
        ubyte count = peek($c102)
        pokew($c110, workload_run(seed, count))
    }
}
