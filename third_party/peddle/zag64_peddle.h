#ifndef ZAG64_PEDDLE_H
#define ZAG64_PEDDLE_H

#include <stddef.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

typedef struct Zag64Peddle Zag64Peddle;

typedef struct Zag64PeddleRegs {
    uint16_t pc;
    uint16_t pc0;
    uint8_t sp;
    uint8_t a;
    uint8_t x;
    uint8_t y;
    uint8_t p;
    uint64_t cycles;
    uint64_t instructions;
} Zag64PeddleRegs;

Zag64Peddle *zag64_peddle_create(void);
void zag64_peddle_destroy(Zag64Peddle *machine);
void zag64_peddle_reset(Zag64Peddle *machine);
void zag64_peddle_clear_memory(Zag64Peddle *machine);
void zag64_peddle_load(Zag64Peddle *machine, uint16_t address, const uint8_t *bytes, size_t len);
uint8_t zag64_peddle_read(const Zag64Peddle *machine, uint16_t address);
uint8_t zag64_peddle_read_reu(const Zag64Peddle *machine, uint32_t address);
void zag64_peddle_write(Zag64Peddle *machine, uint16_t address, uint8_t value);
void zag64_peddle_set_pc(Zag64Peddle *machine, uint16_t pc);
void zag64_peddle_set_sp(Zag64Peddle *machine, uint8_t sp);
void zag64_peddle_set_a(Zag64Peddle *machine, uint8_t value);
void zag64_peddle_set_x(Zag64Peddle *machine, uint8_t value);
void zag64_peddle_set_y(Zag64Peddle *machine, uint8_t value);
void zag64_peddle_set_p(Zag64Peddle *machine, uint8_t value);
void zag64_peddle_step_instruction(Zag64Peddle *machine);
Zag64PeddleRegs zag64_peddle_regs(const Zag64Peddle *machine);

#ifdef __cplusplus
}
#endif

#endif
