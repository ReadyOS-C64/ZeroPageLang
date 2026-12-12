#include "../../third_party/peddle/zeropage_peddle.cpp"

#include <array>
#include <cstdio>
#include <fstream>

// Records are produced by the actual Zig byte-domain implementation. This
// oracle executes NMOS instructions instead of reproducing their arithmetic.
// Record: operation, operand, input(lo,hi,known,value), output(same four bytes).
class NativeByteProbe : public ZeroPagePeddleMachine {
public:
    uint64_t cases = 0;
    uint64_t records = 0;
    uint64_t native_steps = 0;

    uint64_t elapsed_cycles() const { return clock; }

    bool verify(const std::array<uint8_t, 10> &r) {
        if (r[0] > 10 || r[2] > r[3] || (r[0] < 7 && r[6] > r[7]) ||
            (r[5] & ~r[4]) || (r[9] & ~r[8])) return false;
        const std::array<std::array<uint8_t, 3>, 7> codes = {{
            {{0x29, 0, 0}}, {{0x09, 0, 0}}, {{0x49, 0, 0}},
            {{0xee, 0xe8, 0xc8}}, {{0xce, 0xca, 0x88}},
            {{0x0a, 0x0e, 0}}, {{0x4a, 0x4e, 0}}
        }};
        const unsigned variants = r[0] >= 7 || r[0] < 3 ? 1 : r[0] < 5 ? 3 : 2;
        bool reached = false;
        for (unsigned variant = 0; variant < variants; ++variant) {
            const auto opcode = r[0] >= 7 ? 0xc9 : codes[r[0]][variant];
            memory[0x2000] = opcode;
            memory[0x2001] = r[0] < 3 || r[0] >= 7 ? r[1] : 0;
            memory[0x2002] = 0x60;
            if (r[0] >= 7) {
                static constexpr uint8_t branches[] = {0x90, 0xb0, 0xf0, 0xd0};
                memory[0x2002] = branches[r[0] - 7];
                memory[0x2003] = 1;
                memory[0x2004] = memory[0x2005] = 0xea;
            }
            for (unsigned input = r[2]; input <= r[3]; ++input) {
                if ((input & r[4]) != r[5]) continue;
                reached = true;
                for (unsigned status = 0; status < 256; ++status) {
                    setPc(0x2000);
                    reg.a = reg.x = reg.y = static_cast<uint8_t>(input);
                    reg.sp = 0xf7;
                    setP(static_cast<uint8_t>(status));
                    memory[0x6000] = static_cast<uint8_t>(input);
                    memory[0x6001] = 0xa5;
                    stepInstruction();
                    ++native_steps;
                    if (r[0] >= 7) {
                        stepInstruction();
                        ++native_steps;
                        if (reg.pc != 0x2004 && reg.pc != 0x2005) return false;
                        ++cases;
                        if (reg.pc == 0x2004) continue;
                    }
                    uint8_t got = reg.a;
                    if (r[0] == 3 || r[0] == 4)
                        got = variant == 0 ? memory[0x6000] : variant == 1 ? reg.x : reg.y;
                    else if (r[0] >= 5 && r[0] < 7 && variant == 1)
                        got = memory[0x6000];
                    if (got < r[6] || got > r[7] || (got & r[8]) != r[9] ||
                        reg.sp != 0xf7 || memory[0x6001] != 0xa5) {
                        std::fprintf(stderr,
                            "byte enclosure failed: record=%llu op=%02x input=%u P=%02x got=%u expected=[%u,%u] known=%02x value=%02x\n",
                            static_cast<unsigned long long>(records), opcode, input, status,
                            got, r[6], r[7], r[8], r[9]);
                        return false;
                    }
                    if (r[0] < 7) ++cases;
                }
            }
        }
        ++records;
        return reached;
    }
};

int main(int argc, char **argv) {
    if (argc != 2) return 2;
    std::ifstream input(argv[1], std::ios::binary);
    if (!input) return 2;
    NativeByteProbe cpu;
    std::array<uint8_t, 10> row;
    while (input.read(reinterpret_cast<char *>(row.data()), row.size()))
        if (!cpu.verify(row)) return 1;
    if (!input.eof() || input.gcount() != 0 || cpu.records == 0) return 2;
    std::printf("{\"status\":\"green\",\"records\":%llu,\"cases\":%llu,\"native_instructions\":%llu,\"cycles\":%llu,\"statuses_per_input\":256}\n",
        static_cast<unsigned long long>(cpu.records),
        static_cast<unsigned long long>(cpu.cases),
        static_cast<unsigned long long>(cpu.native_steps),
        static_cast<unsigned long long>(cpu.elapsed_cycles()));
}
