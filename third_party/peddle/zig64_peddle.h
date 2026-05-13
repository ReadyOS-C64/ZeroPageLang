#ifndef ZIG64_PEDDLE_H
#define ZIG64_PEDDLE_H

#include <stddef.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

typedef struct Zig64Peddle Zig64Peddle;

typedef struct Zig64PeddleRegs {
    uint16_t pc;
    uint16_t pc0;
    uint8_t sp;
    uint8_t a;
    uint8_t x;
    uint8_t y;
    uint8_t p;
    uint64_t cycles;
    uint64_t instructions;
} Zig64PeddleRegs;

Zig64Peddle *zig64_peddle_create(void);
void zig64_peddle_destroy(Zig64Peddle *machine);
void zig64_peddle_reset(Zig64Peddle *machine);
void zig64_peddle_clear_memory(Zig64Peddle *machine);
void zig64_peddle_load(Zig64Peddle *machine, uint16_t address, const uint8_t *bytes, size_t len);
uint8_t zig64_peddle_read(const Zig64Peddle *machine, uint16_t address);
void zig64_peddle_write(Zig64Peddle *machine, uint16_t address, uint8_t value);
void zig64_peddle_set_pc(Zig64Peddle *machine, uint16_t pc);
void zig64_peddle_set_sp(Zig64Peddle *machine, uint8_t sp);
void zig64_peddle_set_a(Zig64Peddle *machine, uint8_t value);
void zig64_peddle_set_x(Zig64Peddle *machine, uint8_t value);
void zig64_peddle_set_y(Zig64Peddle *machine, uint8_t value);
void zig64_peddle_set_p(Zig64Peddle *machine, uint8_t value);
void zig64_peddle_step_instruction(Zig64Peddle *machine);
Zig64PeddleRegs zig64_peddle_regs(const Zig64Peddle *machine);

#ifdef __cplusplus
}
#endif

#endif
