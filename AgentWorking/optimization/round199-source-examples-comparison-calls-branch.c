#include <stdint.h>
#define READ_BYTE(a) (*(volatile uint8_t *)(a))
#define READ_WORD(a) (*(volatile uint16_t *)(a))
#define WRITE_WORD(a,v) (*(volatile uint16_t *)(a) = (v))

static uint16_t workload_charge(uint16_t total, uint8_t sample) {
    if (sample < 64) return total + 3;
    if (sample < 160) return total + 0x0100;
    return total + 0x0200;
}
static uint16_t workload_run(uint16_t seed, uint8_t first, uint8_t count) {
    uint16_t total = seed; uint8_t sample = first; uint8_t i = 0;
    while (i < count) { total = workload_charge(total, sample); sample += 9; i += 1; }
    return total;
}

__noinline void benchmark(void) {
    const uint16_t seed = READ_WORD(0xc100);
    const uint8_t sample = READ_BYTE(0xc102);
    const uint8_t count = READ_BYTE(0xc103);
    WRITE_WORD(0xc110, workload_run(seed, sample, count));
}
int main(void) { benchmark(); return 0; }
