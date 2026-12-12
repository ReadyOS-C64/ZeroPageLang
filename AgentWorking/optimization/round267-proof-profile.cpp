#include "zeropage_peddle.cpp"

// A flat MOS6510 CPU benchmark with explicit source-function timing. Each
// access has a read/write bit for startup, measured work, and teardown.
class CalibrationMachine : public ZeroPagePeddleMachine {
public:
    uint64_t visits[65536]{},costs[65536]{};
    uint8_t accesses[65536];
    uint8_t phase = 0;
    uint8_t minimum_sp = 255;
    uint32_t rom_calls = 0;
    static constexpr uint16_t sentinel = 0xce00;
    static constexpr uint8_t initial_sp = 0xf7;

    int run(uint16_t sys, uint16_t benchmark, uint16_t origin, uint32_t end,
            bool permit_boot_rom, uint8_t *memory_image, uint8_t *access_image, uint64_t *stats) {
        std::memcpy(memory, memory_image, 65536);
        std::memset(accesses, 0, sizeof(accesses));
        phase = 0;
        rom_calls = 0;
        minimum_sp = initial_sp;
        resetCpu();
        setPc(sys);
        reg.a = reg.x = reg.y = 0;
        reg.sp = initial_sp;
        setP(0x24);
        const uint64_t initial_clock = clock;
        uint16_t return_pc = 0;
        uint8_t caller_sp = 0;
        for (unsigned i = 0; i < 1000000; ++i) {
            if (reg.pc == sentinel) {
                if (phase != 2 || reg.sp != initial_sp + 2) return fail(6, stats);
                stats[4] = instructions - stats[2] - stats[0];
                stats[5] = clock - initial_clock - stats[3] - stats[1];
                stats[6] = rom_calls;
                stats[7] = reg.sp;
                stats[8] = minimum_sp;
                std::memcpy(memory_image, memory, 65536);
                std::memcpy(access_image, accesses, 65536);
                return 0;
            }
            if (reg.pc == benchmark) {
                if (phase != 0 || reg.sp > initial_sp) return fail(1, stats);
                const auto lo = memory[0x100 + uint8_t(reg.sp + 1)];
                const auto hi = memory[0x100 + uint8_t(reg.sp + 2)];
                return_pc = uint16_t((lo | (hi << 8)) + 1);
                caller_sp = uint8_t(reg.sp + 2);
                stats[0] = instructions;
                stats[1] = clock - initial_clock;
                phase = 1;
            } else if (phase == 1 && reg.pc == return_pc && reg.sp == caller_sp) {
                stats[2] = instructions - stats[0];
                stats[3] = clock - initial_clock - stats[1];
                phase = 2;
            }
            if (reg.pc < origin || reg.pc >= end) {
                // The stock Prog8 launcher invokes these KERNAL services for
                // system setup/cleanup. Their real devices are outside the CPU
                // benchmark. Accept only these documented calls outside the
                // timed entry and model each as an inert return.
                const bool documented_rom = reg.pc == 0xff81 || reg.pc == 0xff84 ||
                                            reg.pc == 0xff8a || reg.pc == 0xff99 || reg.pc == 0xffcc;
                if (!(permit_boot_rom && phase != 1 && documented_rom)) return fail(2, stats);
                ++rom_calls;
                memory[reg.pc] = 0x60;
            }
            if (memory[reg.pc] == 0) return fail(3, stats);
            const auto measured_pc = reg.pc;const auto measured_clock = clock;const bool measured=phase==1;
            stepInstruction();
            if(measured){++visits[measured_pc];costs[measured_pc]+=clock-measured_clock;}
            minimum_sp = std::min(minimum_sp, reg.sp);
            if (phase == 1 && reg.pc == sentinel && reg.sp == caller_sp && return_pc == sentinel) {
                stats[2] = instructions - stats[0];
                stats[3] = clock - initial_clock - stats[1];
                phase = 2;
            }
        }
        return fail(4, stats);
    }

protected:
    uint8_t read(peddle::u16 address) override {
        accesses[address] |= 1 << (phase * 2);
        return ZeroPagePeddleMachine::read(address);
    }

    void write(peddle::u16 address, peddle::u8 value) override {
        accesses[address] |= 2 << (phase * 2);
        ZeroPagePeddleMachine::write(address, value);
    }

private:
    int fail(int code, uint64_t *stats) {
        stats[9] = reg.pc;
        stats[10] = phase;
        stats[11] = reg.sp;
        return code;
    }
};

extern "C" {
CalibrationMachine *calibration_create() { return new CalibrationMachine; }
void calibration_profile(CalibrationMachine *m,uint64_t *visits,uint64_t *costs){std::memcpy(visits,m->visits,sizeof(m->visits));std::memcpy(costs,m->costs,sizeof(m->costs));}
void calibration_destroy(CalibrationMachine *m) { delete m; }
int calibration_run(CalibrationMachine *m, uint16_t sys, uint16_t bench, uint16_t origin, uint32_t end,
                    bool permit_boot_rom, uint8_t *image, uint8_t *accesses, uint64_t *stats) {
    return m->run(sys, bench, origin, end, permit_boot_rom, image, accesses, stats);
}
}
