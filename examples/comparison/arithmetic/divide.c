#include <stdint.h>

static uint16_t divide(uint16_t numerator, uint16_t denominator) {
    uint16_t bits = numerator, quotient = 0, remainder = 0;
    uint8_t count = 16;
    while (count != 0) {
        --count;
        remainder = (remainder << 1) | (bits >> 15);
        bits <<= 1;
        quotient <<= 1;
        if (remainder >= denominator) {
            remainder -= denominator;
            quotient |= 1;
        }
    }
    return quotient;
}

static uint16_t adjusted(uint16_t a, uint16_t b) {
    return divide(a, b) + 1;
}

__noinline void benchmark(void) {
    const uint16_t a = *(volatile uint16_t *)0xc100;
    const uint16_t b = *(volatile uint16_t *)0xc102;
    *(volatile uint16_t *)0xc110 = adjusted(a, b);
    *(volatile uint16_t *)0xc112 = adjusted(b, a);
}
int main(void) { benchmark(); return 0; }
