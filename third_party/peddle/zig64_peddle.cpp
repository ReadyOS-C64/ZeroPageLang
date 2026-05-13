#include "zig64_peddle.h"

#include "Peddle/Peddle.h"

#include <cstring>

class Zig64PeddleMachine : public peddle::Peddle {
public:
    uint8_t memory[65536];
    uint64_t instructions;
    uint8_t cia_timer;
    uint8_t raster_toggle;

    Zig64PeddleMachine()
    {
        setModel(peddle::MOS_6510);
        clearMemory();
        instructions = 0;
        cia_timer = 0;
        raster_toggle = 0;
        resetCpu();
    }

    void clearMemory()
    {
        std::memset(memory, 0, sizeof(memory));
    }

    void resetCpu()
    {
        reset();
        reg.sp = 0xff;
        instructions = 0;
        cia_timer = 0;
        raster_toggle = 0;
    }

    void setPc(uint16_t pc)
    {
        reg.pc = pc;
        reg.pc0 = pc;
        next = peddle::fetch;
    }

    void stepInstruction()
    {
        executeInstruction();
        instructions += 1;
    }

protected:
    peddle::u8 read(peddle::u16 addr) override
    {
        if (addr == 0xdc04) {
            cia_timer = static_cast<uint8_t>(cia_timer + 1);
            return cia_timer;
        }
        if (addr == 0xd012) {
            raster_toggle ^= 1;
            return raster_toggle;
        }
        return memory[addr];
    }

    void write(peddle::u16 addr, peddle::u8 val) override
    {
        memory[addr] = val;
    }

    peddle::u8 readDasm(peddle::u16 addr) const override
    {
        return memory[addr];
    }
};

struct Zig64Peddle {
    Zig64PeddleMachine machine;
};

Zig64Peddle *zig64_peddle_create(void)
{
    return new Zig64Peddle;
}

void zig64_peddle_destroy(Zig64Peddle *machine)
{
    delete machine;
}

void zig64_peddle_reset(Zig64Peddle *machine)
{
    machine->machine.resetCpu();
}

void zig64_peddle_clear_memory(Zig64Peddle *machine)
{
    machine->machine.clearMemory();
}

void zig64_peddle_load(Zig64Peddle *machine, uint16_t address, const uint8_t *bytes, size_t len)
{
    if (len > 65536u - address) len = 65536u - address;
    std::memcpy(&machine->machine.memory[address], bytes, len);
}

uint8_t zig64_peddle_read(const Zig64Peddle *machine, uint16_t address)
{
    return machine->machine.memory[address];
}

void zig64_peddle_write(Zig64Peddle *machine, uint16_t address, uint8_t value)
{
    machine->machine.memory[address] = value;
}

void zig64_peddle_set_pc(Zig64Peddle *machine, uint16_t pc)
{
    machine->machine.setPc(pc);
}

void zig64_peddle_set_sp(Zig64Peddle *machine, uint8_t sp)
{
    machine->machine.reg.sp = sp;
}

void zig64_peddle_set_a(Zig64Peddle *machine, uint8_t value)
{
    machine->machine.reg.a = value;
}

void zig64_peddle_set_x(Zig64Peddle *machine, uint8_t value)
{
    machine->machine.reg.x = value;
}

void zig64_peddle_set_y(Zig64Peddle *machine, uint8_t value)
{
    machine->machine.reg.y = value;
}

void zig64_peddle_set_p(Zig64Peddle *machine, uint8_t value)
{
    machine->machine.setP(value);
}

void zig64_peddle_step_instruction(Zig64Peddle *machine)
{
    machine->machine.stepInstruction();
}

Zig64PeddleRegs zig64_peddle_regs(const Zig64Peddle *machine)
{
    Zig64PeddleRegs regs = {};
    regs.pc = machine->machine.reg.pc;
    regs.pc0 = machine->machine.reg.pc0;
    regs.sp = machine->machine.reg.sp;
    regs.a = machine->machine.reg.a;
    regs.x = machine->machine.reg.x;
    regs.y = machine->machine.reg.y;
    regs.p = machine->machine.getP();
    regs.cycles = static_cast<uint64_t>(machine->machine.clock);
    regs.instructions = machine->machine.instructions;
    return regs;
}
