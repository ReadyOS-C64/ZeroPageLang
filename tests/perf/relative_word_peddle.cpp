#include "../../third_party/peddle/zeropage_peddle.cpp"
#include <array>
#include <cstdio>
#include <fstream>
#include <vector>

// Execute actual normal-CLI tails. The plan binds exact retired temporary
// store/load PCs and typed compiler-scratch offsets; no source cell, CPU flag,
// instruction, or caller return payload is changed to make a pair agree.
struct Access {
    unsigned address, value;
    bool write;
    bool operator==(const Access &) const = default;
};
struct Tail {
    unsigned begin, end;
    std::vector<unsigned> stores, loads, cuts;
};
class RelativeWordMachine : public ZeroPagePeddleMachine {
public:
    Tail tail;
    std::vector<Access> accesses;
    std::vector<unsigned> store_dummy_reads;
    std::vector<uint64_t> cuts;
    std::array<uint8_t, 256> own_hardware;
    std::array<uint8_t, 512> own_ram;
    unsigned current_pc = 0, current_op = 0, prior_a = 0, prior_sp = 0;
    unsigned frame = 0, scratch = 0, scratch_size = 0, pushes = 0, pops = 0, peak = 0;
    bool auditing = false, valid = true;

    static bool has(const std::vector<unsigned> &pcs, unsigned pc) {
        return std::find(pcs.begin(), pcs.end(), pc) != pcs.end();
    }
    bool load(const char *path) {
        std::ifstream f(path, std::ios::binary);
        std::vector<uint8_t> bytes((std::istreambuf_iterator<char>(f)), {});
        if (bytes.size() < 3) return false;
        const unsigned base = bytes[0] | unsigned(bytes[1]) << 8;
        if (base + bytes.size() - 2 > 0xc000) return false;
        std::copy(bytes.begin() + 2, bytes.end(), memory + base);
        return true;
    }
    uint64_t state() const {
        return reg.a | uint64_t(reg.x) << 8 | uint64_t(reg.y) << 16 |
               uint64_t(getP()) << 24 | uint64_t(reg.sp) << 32;
    }
    bool run(unsigned lhs, unsigned rhs, unsigned status, unsigned initial_sp, unsigned fp) {
        accesses.clear(); store_dummy_reads.clear(); cuts.clear(); pushes = pops = peak = 0;
        valid = true; frame = fp; clock = 0;
        for (unsigned i = 0; i < 256; ++i) {
            memory[0xc800 + i] = uint8_t(i * 29 + 0x73);
            memory[0xc900 + i] = uint8_t(i * 17 + 0x59);
            memory[0x100 + i] = own_hardware[i] = uint8_t(i * 37 + 0xa5);
        }
        memory[0xf9] = fp; memory[0xfa] = fp >> 8;
        memory[fp] = lhs; memory[fp + 1] = lhs >> 8;
        memory[fp + 2] = rhs; memory[fp + 3] = rhs >> 8;
        memory[fp + 4] = 0; // Full source depth parameter, retained and read-only.
        std::copy(memory + 0xc800, memory + 0xca00, own_ram.begin());
        reg.a = 0x59; reg.x = 0xa6; reg.y = 0x37; reg.sp = initial_sp;
        setP(status); setPc(tail.begin);
        unsigned depth = 0;
        for (unsigned i = 0; i < 160 && reg.pc != tail.end && valid; ++i) {
            current_pc = reg.pc; current_op = memory[current_pc];
            prior_a = reg.a; prior_sp = reg.sp;
            if (current_op == 0 || current_op == 0x20 || current_op == 0x60 ||
                current_op == 0x40 || current_op == 0x4c) return false;
            const unsigned popped = own_hardware[uint8_t(prior_sp + 1)];
            auditing = true; stepInstruction(); auditing = false;
            if (current_op == 0x48) {
                ++pushes; ++depth; peak = std::max(peak, depth);
                if (reg.sp != uint8_t(prior_sp - 1)) return false;
            } else if (current_op == 0x68) {
                if (depth == 0 || reg.a != popped || reg.sp != uint8_t(prior_sp + 1)) return false;
                ++pops; --depth;
            } else if (reg.sp != prior_sp) return false;
            if (has(tail.cuts, current_pc)) cuts.push_back(state());
        }
        if (!valid || reg.pc != tail.end || depth || reg.sp != initial_sp || pushes != pops) return false;
        for (unsigned i = 0; i < 256; ++i)
            if (memory[0x100 + i] != own_hardware[i]) return false;
        for (unsigned i = 0; i < 512; ++i)
            if (memory[0xc800 + i] != own_ram[i]) return false;
        return memory[fp] == uint8_t(lhs) && memory[fp + 1] == uint8_t(lhs >> 8) &&
               memory[fp + 2] == uint8_t(rhs) && memory[fp + 3] == uint8_t(rhs >> 8) && memory[fp + 4] == 0;
    }
protected:
    peddle::u8 read(peddle::u16 address) override {
        const uint8_t value = ZeroPagePeddleMachine::read(address);
        if (auditing && address >= 0xc000 && address < 0xd000 &&
            !has(tail.stores, current_pc) && !has(tail.loads, current_pc)) {
            if (current_op == 0x91) {
                // STA's NMOS dummy read does not consume the previous retired
                // compiler temporary. Verify its exact bus address and retain
                // its address journal, while each phase's RAM replay binds its
                // actual private value. This is never a source/MMIO read.
                if (frame + reg.y < frame + scratch || frame + reg.y >= frame + scratch + scratch_size ||
                    address != ((frame & 0xff00) | ((frame + reg.y) & 255))) valid = false;
                store_dummy_reads.push_back(address);
            } else accesses.push_back({unsigned(address), value, false});
        }
        return value;
    }
    void write(peddle::u16 address, peddle::u8 value) override {
        if (auditing) {
            if (address >= 0x100 && address < 0x200) {
                if (current_op != 0x48 || address != 0x100 + prior_sp || value != prior_a) valid = false;
                own_hardware[address - 0x100] = value;
            } else {
                if (address < frame + scratch || address >= frame + scratch + scratch_size) valid = false;
                if (current_op != 0x91 || value != prior_a || address < 0xc800 || address >= 0xca00) valid = false;
                else own_ram[address - 0xc800] = value;
                if (has(tail.stores, current_pc)) {
                    if (address != frame + scratch || value != prior_a) valid = false;
                } else accesses.push_back({unsigned(address), value, true});
            }
        }
        ZeroPagePeddleMachine::write(address, value);
    }
};

static bool vector_in(std::ifstream &plan, std::vector<unsigned> &v) {
    unsigned count, value;
    if (!(plan >> count) || count > 16) return false;
    while (count--) { if (!(plan >> value)) return false; v.push_back(value); }
    return true;
}
int main(int argc, char **argv) {
    if (argc != 4) return 2;
    RelativeWordMachine before, after;
    if (!before.load(argv[1]) || !after.load(argv[2])) return 2;
    std::ifstream plan(argv[3]);
    unsigned functions;
    if (!(plan >> functions) || functions != 3) return 2;
    uint64_t pairs = 0, before_cycles = 0, after_cycles = 0, native_steps = 0;
    unsigned before_peak = 0, after_peak = 0;
    for (unsigned fn = 0; fn < functions; ++fn) {
        before.tail = {}; after.tail = {};
        if (!(plan >> before.tail.begin >> before.tail.end >> after.tail.begin >> after.tail.end >> before.scratch >> before.scratch_size)) return 2;
        after.scratch = before.scratch;
        after.scratch_size = before.scratch_size;
        if (!vector_in(plan, before.tail.stores) || !vector_in(plan, before.tail.loads) ||
            !vector_in(plan, before.tail.cuts) || !vector_in(plan, after.tail.cuts)) return 2;
        auto check = [&](unsigned lhs, unsigned rhs, unsigned status, unsigned sp, unsigned fp) {
            const auto old_steps = before.instructions, new_steps = after.instructions;
            const bool a = before.run(lhs, rhs, status, sp, fp), b = after.run(lhs, rhs, status, sp, fp);
            const bool oracle = (status & 8) || (uint16_t(before.reg.a | unsigned(before.reg.x) << 8) ==
                uint16_t(fn == 0 ? lhs + rhs : fn == 1 ? lhs - rhs : 2 * lhs));
            if (!a || !b || !oracle || before.state() != after.state() || before.cuts != after.cuts ||
                before.accesses != after.accesses || before.store_dummy_reads != after.store_dummy_reads || after.clock >= before.clock) {
                std::fprintf(stderr, "relative pair failed fn=%u lhs=%u rhs=%u P=%u SP=%u FP=%x valid=%u/%u oracle=%u state=%u cuts=%u accesses=%u cycles=%llu/%llu\n",
                             fn,lhs,rhs,status,sp,fp,a,b,oracle,before.state()==after.state(),before.cuts==after.cuts,before.accesses==after.accesses,
                             (unsigned long long)before.clock,(unsigned long long)after.clock);
                return false;
            }
            ++pairs; before_cycles += before.clock; after_cycles += after.clock;
            native_steps += before.instructions - old_steps + after.instructions - new_steps;
            before_peak = std::max(before_peak, before.peak); after_peak = std::max(after_peak, after.peak);
            return true;
        };
        for (unsigned ah : {0u, 1u, 0x7fu, 0x80u, 0xffu})
            for (unsigned bh : {0u, 1u, 0x7fu, 0x80u, 0xffu})
                for (unsigned al = 0; al < 256; ++al) for (unsigned bl = 0; bl < 256; ++bl)
                    if (!check(al | ah << 8, bl | bh << 8, 0x24, 0xf7, 0xc8fc)) return 1;
        for (unsigned status = 0; status < 256; ++status) for (unsigned sp = 0; sp < 256; ++sp)
            for (unsigned fp : {0xc8fcu, 0xc8fdu, 0xc8feu, 0xc8ffu, 0xc900u, 0xc901u, 0xc980u, 0xc9efu})
                for (unsigned lhs : {0u, 255u, 0x8000u, 0xffffu})
                    if (!check(lhs, uint16_t(lhs ^ 0x8101), status, sp, fp)) return 1;
    }
    std::printf("{\"status\":\"green\",\"native_pairs\":%llu,\"native_instructions\":%llu,\"cycles\":[%llu,%llu],\"tail_hardware_peak\":[%u,%u],\"all_statuses\":256,\"all_stack_pointers\":256,\"frame_bases\":8}\n",
                (unsigned long long)pairs,(unsigned long long)native_steps,(unsigned long long)before_cycles,(unsigned long long)after_cycles,before_peak,after_peak);
}
