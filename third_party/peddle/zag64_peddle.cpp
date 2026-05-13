#include "zag64_peddle.h"

#include "Peddle/Peddle.h"

#include <cstring>

class Zag64PeddleMachine : public peddle::Peddle {
public:
    uint8_t memory[65536];
    uint64_t instructions;
    uint8_t cia_timer;
    uint8_t raster_toggle;

    Zag64PeddleMachine()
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

struct Zag64Peddle {
    Zag64PeddleMachine machine;
};

Zag64Peddle *zag64_peddle_create(void)
{
    return new Zag64Peddle;
}

void zag64_peddle_destroy(Zag64Peddle *machine)
{
    delete machine;
}

void zag64_peddle_reset(Zag64Peddle *machine)
{
    machine->machine.resetCpu();
}

void zag64_peddle_clear_memory(Zag64Peddle *machine)
{
    machine->machine.clearMemory();
}

void zag64_peddle_load(Zag64Peddle *machine, uint16_t address, const uint8_t *bytes, size_t len)
{
    if (len > 65536u - address) len = 65536u - address;
    std::memcpy(&machine->machine.memory[address], bytes, len);
}

uint8_t zag64_peddle_read(const Zag64Peddle *machine, uint16_t address)
{
    return machine->machine.memory[address];
}

void zag64_peddle_write(Zag64Peddle *machine, uint16_t address, uint8_t value)
{
    machine->machine.memory[address] = value;
}

void zag64_peddle_set_pc(Zag64Peddle *machine, uint16_t pc)
{
    machine->machine.setPc(pc);
}

void zag64_peddle_set_sp(Zag64Peddle *machine, uint8_t sp)
{
    machine->machine.reg.sp = sp;
}

void zag64_peddle_set_a(Zag64Peddle *machine, uint8_t value)
{
    machine->machine.reg.a = value;
}

void zag64_peddle_set_x(Zag64Peddle *machine, uint8_t value)
{
    machine->machine.reg.x = value;
}

void zag64_peddle_set_y(Zag64Peddle *machine, uint8_t value)
{
    machine->machine.reg.y = value;
}

void zag64_peddle_set_p(Zag64Peddle *machine, uint8_t value)
{
    machine->machine.setP(value);
}

void zag64_peddle_step_instruction(Zag64Peddle *machine)
{
    machine->machine.stepInstruction();
}

Zag64PeddleRegs zag64_peddle_regs(const Zag64Peddle *machine)
{
    Zag64PeddleRegs regs = {};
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
