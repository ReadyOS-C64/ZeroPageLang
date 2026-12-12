%zeropage basicsafe

main {
    sub start() { benchmark() }
    sub divide(uword numerator, uword denominator) -> uword {
        uword bits = numerator
        uword quotient = 0
        uword remainder = 0
        ubyte count = 16
        while (count != 0) {
            count -= 1
            remainder = (remainder << 1) | (bits >> 15)
            bits <<= 1
            quotient <<= 1
            if (remainder >= denominator) {
                remainder -= denominator
                quotient |= 1
            }
        }
        return quotient
    }
    sub adjusted(uword a, uword b) -> uword {
        return divide(a, b) + 1
    }
    sub benchmark() {
        uword a = peekw($c100)
        uword b = peekw($c102)
        pokew($c110, adjusted(a, b))
        pokew($c112, adjusted(b, a))
    }
}
