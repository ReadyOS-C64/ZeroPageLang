// Full demo images, including JSR and RTS bus payloads. The only additional
// permitted object is the private X save. Normalize data by map byte and
// calls by the callee's actual entry label. Exclude harness cycles.
#include "zeropage_peddle.cpp"
#include <array>
#include <cassert>
#include <fstream>
#include <iostream>
#include <vector>

using U = unsigned;
using Events = std::vector<std::pair<U, U>>;

struct Machine : ZeroPagePeddleMachine {
    std::array<uint8_t, 65536> image{};
    std::array<U, 65536> data{}, entries{};
    Events trace;
    U start, stop, save, peak, writes, calls, saves, restores;
    bool running = false;
    U word(U addr) { return memory[addr] | U(memory[addr + 1]) << 8; }
    U stack(U s) { return 256 + (s & 255); }
    void load(const char *file, std::ifstream &plan) {
        std::ifstream input(file, std::ios::binary);
        assert(input.get() == 1 && input.get() == 8);
        input.read((char*)image.data() + 0x801, 0x2000);
        assert(input.eof() && input.gcount() > 0);
        U n;
        assert(plan >> start >> stop >> save >> n);
        for (U i = 1, address; i <= n; i++) {
            assert(plan >> address && address < 65536 && !data[address]);
            data[address] = i;
        }
        assert(plan >> n);
        for (U i = 1, address; i <= n; i++) {
            assert(plan >> address && address < 65536);
            entries[address] = i;
        }
    }
    void write(peddle::u16 at, peddle::u8 value) override {
        if (running) {
            if (at == save && save) {
                assert(saves == restores && reg.x == value);
                saves++;
            } else if (at >= 0x100 && at < 0x200) {
                assert(memory[reg.pc0] == 0x20);
            } else {
                assert(data[at] || (at >= 0x400 && at < 0x800) || (at >= 0xd800 && at < 0xdc00));
                trace.emplace_back(data[at] ? 65536 + data[at] : at, value);
                writes++;
            }
        }
        ZeroPagePeddleMachine::write(at, value);
    }
    U state() { return U(reg.a) | U(reg.x) << 8 | U(reg.y) << 16 | U(getP()) << 24; }
    U run(U flags, U sp, U seed) {
        std::copy(image.begin(), image.end(), memory);
        resetCpu();
        trace.clear();
        clock = peak = writes = calls = saves = restores = 0;
        setPc(start);
        setP(flags);
        reg.sp = sp;
        reg.a = seed ^ 0x56;
        reg.x = seed;
        reg.y = seed ^ 0xa7;
        if (save) memory[save] = ~seed;
        std::vector<U> returns;
        running = true;
        while (reg.pc != stop) {
            assert(clock < 100000);
            U pc = reg.pc, op = memory[pc], old = reg.sp;
            if (op == 0x60) {
                assert(!returns.empty());
                U addr = memory[stack(old + 1)] | U(memory[stack(old + 2)]) << 8;
                assert(addr == returns.back());
                trace.emplace_back(0x30000 + old, state());
            }
            if (op == 0x20) {
                U target = entries[word(pc + 1)];
                assert(target && saves == restores);
                trace.emplace_back(0x20000 + target, state());
                calls++;
            }
            if (op == 0xae && word(pc + 1) == save && save) {
                assert(restores + 1 == saves);
                restores++;
            }
            stepInstruction();
            if (op == 0x20) {
                assert(reg.sp == ((old - 2) & 255));
                assert(memory[stack(old)] == (pc + 2) >> 8);
                assert(memory[stack(old - 1)] == ((pc + 2) & 255));
                returns.push_back(pc + 2);
            } else if (op == 0x60) {
                assert(reg.pc == returns.back() + 1 && reg.sp == ((old + 2) & 255));
                returns.pop_back();
            }
            peak = std::max(peak, (sp - reg.sp) & 255);
        }
        running = false;
        assert(reg.sp == sp && returns.empty() && saves == restores);
        trace.emplace_back(0x40000 + reg.sp, state());
        return clock;
    }
};

int main(int argc, char **argv) {
    assert(argc == 4);
    Machine a, b;
    std::ifstream plan(argv[3]);
    a.load(argv[1], plan);
    b.load(argv[2], plan);
    U cases = 0, writes = 0, calls = 0, peak = 0, saves = 0;
    U minGain = 100000, maxGain = 0;
    for (U bits = 0; bits < 64; bits++) {
        U flags = 0x20 | (bits & 15) | ((bits & 48) << 2);
        for (U sp : {0u, 1u, 127u, 241u, 255u}) {
            U seed = (bits * 37 + sp) & 255;
            U before = a.run(flags, sp, seed), after = b.run(flags, sp, seed);
            assert(a.trace == b.trace && a.peak == b.peak && before >= after);
            assert((!a.save || a.saves > 0) && (!b.save || b.saves > 0));
            minGain = std::min(minGain, before - after);
            maxGain = std::max(maxGain, before - after);
            cases++;
            calls += b.calls;
            writes += b.writes;
            peak = std::max(peak, b.peak);
            saves += b.saves;
        }
    }
    std::cout << cases << " " << writes << " " << calls << " " << peak << " "
              << saves << " " << minGain << " " << maxGain << "\n";
}
