#include <stdint.h>
#define READ_BYTE(a) (*(volatile uint8_t *)(a))
#define READ_WORD(a) (*(volatile uint16_t *)(a))
#define WRITE_WORD(a,v) (*(volatile uint16_t *)(a) = (v))

static uint16_t workload_mix(uint16_t word, uint16_t salt) {
    const uint16_t adjusted = salt + 0x0305;
    return word + adjusted;
}
static uint16_t workload_update(uint16_t state, uint16_t input) {
    uint16_t delta = input;
    delta = delta + delta;
    delta = delta + delta;
    const uint16_t left = state + delta;
    const uint16_t right = workload_mix(left, input);
    return right + left;
}
static uint16_t workload_run(uint16_t seed, uint8_t count) {
    uint16_t state = seed; uint16_t i = 0;
    while (i < count) { state = workload_update(state, i); i += 1; }
    return state;
}

__noinline void benchmark(void) {
    const uint16_t seed = READ_WORD(0xc100);
    const uint8_t count = READ_BYTE(0xc102);
    WRITE_WORD(0xc110, workload_run(seed, count));
}
int main(void) { benchmark(); return 0; }
