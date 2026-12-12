#include <stdint.h>
#define READ_BYTE(a) (*(volatile uint8_t *)(a))
#define READ_WORD(a) (*(volatile uint16_t *)(a))
#define WRITE_WORD(a,v) (*(volatile uint16_t *)(a) = (v))

static uint16_t workload_step(uint16_t state, uint16_t input) {
    const uint16_t adjusted = input + 0x8100;
    return state + adjusted;
}
static uint16_t workload_run(uint16_t seed, uint8_t count) {
    uint16_t state = seed; uint16_t i = 0;
    while (i < count) { state = workload_step(state, i + 3); i += 1; }
    return state;
}

__noinline void benchmark(void) {
    const uint16_t seed = READ_WORD(0xc100);
    const uint8_t count = READ_BYTE(0xc102);
    WRITE_WORD(0xc110, workload_run(seed, count));
}
int main(void) { benchmark(); return 0; }
