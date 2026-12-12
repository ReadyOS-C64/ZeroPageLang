// Compare normal CLI images across relocation and caller-side scheduling.
// The plan lists actual code entries and typed parameter byte addresses.
// Each side executes its own JSR/RTS payloads. No registers are patched.
#include "../../third_party/peddle/zeropage_peddle.cpp"
#include <array>
#include <cstdio>
#include <fstream>
#include <stdexcept>

using Bytes = std::vector<unsigned>;
struct Function {
    unsigned entry;
    Bytes params;
};

struct Trace {
    Bytes calls, returns, ports, pushes, saved, final_frames;
    std::vector<uint64_t> states;
    std::vector<uint8_t> stack_frames;
    bool operator==(const Trace &) const = default;
};
static void check(bool ok, const char *reason) {
    if (!ok) throw std::runtime_error(reason);
}

class Machine : public ZeroPagePeddleMachine {
    struct Call { unsigned id, address, sp; };
    std::array<uint8_t, 65536> initial{};
    std::array<uint8_t, 256> hw{};
    std::vector<Function> functions;
    Bytes frame_cells;
    std::vector<Call> active;
    unsigned limit, op, pc, sp, pushed;
    unsigned mix_size = 0;
    bool running = false, wordCurrent = false;
    bool nested = false, forwarded = false;
    bool entryMode = false, branch = false, baseline = false;
    bool wordLoop = false, expression = false, privateWrites = false;
    bool privateY = false, sharedLinks = false, argumentCopy = false;
    bool entryAdd = false, reuseHigh = false;
    unsigned highReads = 0;
    unsigned addReads = 0;
    unsigned copySource = 0, copyReads = 0, copyCalls = 0;
    unsigned linkWrites = 0;
    std::array<unsigned, 3> ySites{};
    unsigned physicalY = 0, sharedY = 0, spillEnd = 0;
    unsigned yEvents = 0;

    // Independently predict physical Y on each side. Project out only
    // the bound saves/restores when comparing the common call trace.
    void predictY() {
        check(reg.y == physicalY, "physical Y");
        if (!mix_size && (pc == ySites[0] || pc == ySites[1])) {
            check(!spillEnd && op == (baseline ? 0x48 : 0xa8), "word save");
            trace.saved.push_back(reg.a);
            spillEnd = pc + 6;
            if (!baseline) physicalY = reg.a;
            ++yEvents;
        } else if (pc == spillEnd) {
            check(op == (baseline ? 0x68 : 0x98), "word restore");
            check((baseline ? memory[256 + ((sp + 1) & 255)] : reg.y) == trace.saved.back(), "saved low");
        } else if (mix_size && baseline && std::find(ySites.begin(), ySites.end(), pc) != ySites.end()) {
            check(op == 0xa0 && memory[pc + 1] == (pc == ySites[2] ? 4 : 0xc8), "removed LDY");
            physicalY = memory[pc + 1];
            ++yEvents;
        } else {
            switch (op) {
                case 0xa0: physicalY = sharedY = memory[pc + 1]; break;
                case 0xa4: physicalY = sharedY = memory[memory[pc + 1]]; break;
                case 0xa8: physicalY = sharedY = reg.a; break;
                case 0xc8:
                    check(reg.y == sharedY, "INY input");
                    physicalY = sharedY = (reg.y + 1) & 255;
                    break;
                // Only these opcodes may execute with divergent Y.
                case 0x18: case 0x20: case 0x38: case 0x48: case 0x4c: case 0x60:
                case 0x68: case 0x69: case 0x6d: case 0x85: case 0x86: case 0x8a: case 0x8d:
                case 0x8e: case 0x90: case 0xa2: case 0xa9: case 0xaa: case 0xad:
                case 0xae: case 0xb0: case 0xb8: case 0xcd: case 0xe8: case 0xee:
                case 0x09: case 0xe9: case 0xed: break;
                default:
                    if (reg.y != sharedY) fprintf(stderr, "PC $%04x opcode $%02x ", pc, op);
                    check(reg.y == sharedY, "live Y consumer");
            }
        }
    }

    std::array<unsigned, 3> writeSites{};
    std::array<uint8_t, 4> liveLocals{};
    unsigned omitted = 0, dummyReads = 0;

    // A later helper may reuse an expired local as scratch. Replay only
    // the retained writes and compare the entire resulting arena.
    void appendFrame(unsigned size) {
        auto &buf = trace.stack_frames;
        const auto start = buf.size();
        buf.insert(buf.end(), memory + 0xc800, memory + 0xc800 + size);
        if (sharedLinks && mix_size) {
            // The old machine must still contain its actual last link.
            // The new machine must preserve both original sentinel bytes.
            for (unsigned i = 0; i < 2; ++i) {
                unsigned seed = initial[0xc808 + i];
                check(memory[0xc808 + i] == (linkWrites ? (i ? 0xc8u : 0u) : seed), "link contents");
                buf[start + 8 + i] = seed;
            }
        }
        if (privateWrites) {
            for (unsigned i = 0; i < liveLocals.size(); ++i) {
                if (!baseline) check(memory[0xc804 + i] == liveLocals[i], "retained scratch");
                buf[start + 4 + i] = liveLocals[i];
            }
        }
    }
    unsigned repeatPush = 0, scratchPush = 0, reloadX = 0, restoredX = 0, scratch = 0;
    unsigned eliminated = 0, checkpoints = 0, scratchWrites = 0, savedLow = 0;
    unsigned bodyLow = 0, exitLow = 0, exits = 0;
    bool loop = false, wordReturns = false, indexedFrames = false;
    unsigned indexedAccesses = 0, fpReads = 0;
    unsigned childPc = 0, outerPc = 0, state = 0, resultAX = 0;
    unsigned childReads = 0, outerReads = 0;
    unsigned compare = 0, counter = 0, high = 0;
    unsigned reloads = 0;
    unsigned localWrites = 0, mixCalls = 0;
    // Only the dead local may differ. Check both representations before
    // excluding those two physical cells from the shared RAM snapshot.
    void nestedSnapshot(unsigned end) {
        for (unsigned a = 0xc800; a < end; ++a) {
            if (a == 0xc806 || a == 0xc807) {
                if (forwarded || !mixCalls) check(memory[a] == initial[a], "unexpected local write");
                else check(memory[a] == memory[a + 6], "local and formal disagree");
            } else trace.stack_frames.push_back(memory[a]);
        }
    }
    void nestedFrame(unsigned id, bool entering) {
        constexpr unsigned base = 0xc800, update = 3, mix = 4;
        const unsigned fp = word(0xf9), top = word(0xf7);
        if (id == update || id == mix) {
            if (entering) {
                check(!active.empty() && active.back().id == id - 1, "nested caller");
                if (id == mix) {
                    ++mixCalls;
                    check(localWrites == (forwarded ? 0 : 2 * mixCalls), "local count");
                }
                check(fp < 0xc900, "frame range");
                const unsigned size = branch ? 3 : 4;
                for (unsigned i = 0; i < size; ++i) trace.calls.push_back(memory[fp + i]);
                params += size;
                if (entryMode && id == update) {
                    ++entries;
                    check(reg.a == memory[base + 2] && (branch || reg.x == 0), "entry register");
                    check((getP() & 0x82) == ((reg.a & 0x80) | (reg.a ? 0 : 2)), "entry NZ");
                }
            }
            check(fp == base + (id == mix ? 12 : 0) && top == fp + (id == mix ? 6 : branch ? 3 : 10), "nested pointers");
        } else if (!entering || id != 0) {
            check(fp == base && top == base, "nested restoration");
        }
        trace.stack_frames.insert(trace.stack_frames.end(), memory + 0xf7, memory + 0xfb);
        nestedSnapshot(base + 18);
    }
    unsigned stack(unsigned s) const {
        return memory[256 + ((s + 1) & 255)] | unsigned(memory[256 + ((s + 2) & 255)]) << 8;
    }
    uint64_t cpu() const {
        return reg.a | uint64_t(reg.x) << 8 | uint64_t(privateY ? sharedY : reg.y) << 16 |
               uint64_t(getP()) << 24 | uint64_t(reg.sp) << 32;
    }
    unsigned word(unsigned a) const { return memory[a] | unsigned(memory[a + 1]) << 8; }

    // The two word benchmarks call mix from both run and adjust. Compare
    // the actual arena, including the saved link, at every call and return.
    void wordFrame(unsigned id, bool entering) {
        constexpr unsigned base = 0xc800, mix = 3, adjust = 4;
        unsigned fp = word(0xf9), top = word(0xf7);
        if (entering && (id == mix || id == adjust)) {
            check(!active.empty(), "missing caller");
            const bool nested = active.back().id == adjust;
            check(active.back().id == 2 || (nested && id == mix), "wrong stack caller");
            check(fp == base + (nested ? 10 : 0), "frame pointer");
            check(top == fp + (id == mix ? mix_size : 8), "stack pointer");
            if ((wordReturns || indexedFrames) && id == adjust) ++entries;
            if (indexedFrames && id == mix) ++mixCalls;
            if (nested && !wordCurrent && !argumentCopy && (!sharedLinks || baseline))
                check(word(fp - 2) == base, "saved link");
            for (unsigned i = 0; i < 4; ++i) trace.calls.push_back(memory[fp + i]);
            params += 4;
        } else if (entering && id != 0) {
            check(fp == base && top == base, "static entry");
        } else if (!entering && id <= 2) {
            check(fp == base && top == base, "stack restoration");
        }
        auto &buf = trace.stack_frames;
        buf.insert(buf.end(), memory + 0xf7, memory + 0xfb);
        appendFrame(16);
    }

public:
    unsigned loopSaving(unsigned count) const { return 4 * count + (mix_size == 5 ? 7 : 6); }
    unsigned indexSaving() const { return mix_size == 5 ? 33 : 84; }
    Trace trace;
    uint64_t cycles = 0, calls = 0, params = 0, steps = 0;
    unsigned peak = 0, entries = 0, comparisons = 0;
    bool divisionX = false;
    unsigned lowPush = 0, highPush = 0, remainder = 0;

    void load(const char *path, std::istream &plan, bool word_stack, const std::string &profile, bool candidate) {
        loop = profile == "--loop-static" || profile == "--loop-stack";
        branch = profile == "--branch-entry" || profile == "--loop-stack";
        entryMode = profile == "--branch-entry" || profile == "--nested-entry";
        nested = entryMode || branch || profile == "--nested-stack" || profile == "--nested-current";
        forwarded = (nested && profile != "--nested-stack") || candidate;
        baseline = !candidate;
        // Current word helpers restore FP directly. The two reserved
        // link bytes must stay untouched on both sides of the comparison.
        wordCurrent = profile == "--word-current";
        wordReturns = profile == "--word-returns";
        indexedFrames = profile == "--indexed-frames";
        wordLoop = profile == "--word-loop-stack" || profile == "--word-loop-static";
        expression = profile == "--expression-static" || profile == "--expression-stack";
        reuseHigh = profile == "--reuse-high-stack" || profile == "--reuse-high-static";
        entryAdd = reuseHigh || profile == "--entry-add-static" || profile == "--entry-add-stack";
        argumentCopy = entryAdd || profile == "--argument-copy-stack" || profile == "--argument-copy-static";
        sharedLinks = argumentCopy || profile == "--shared-links-stack" || profile == "--shared-links-static";
        privateY = profile == "--private-y-stack" || profile == "--private-y-static";
        privateWrites = profile == "--writes-static" || profile == "--writes-stack";
        std::ifstream file(path, std::ios::binary);
        std::vector<uint8_t> bytes((std::istreambuf_iterator<char>(file)), {});
        check(bytes.size() > 2 && bytes[0] == 1 && bytes[1] == 8, "load");
        limit = 0x801 + bytes.size() - 2;
        check(limit < 0x3000, "size");
        for (unsigned i = 0; i < 65536; ++i) initial[i] = (i * 29) ^ (i >> 8) ^ 0x73;
        initial[0] = 0x2f; initial[1] = 0x37;
        std::copy(bytes.begin() + 2, bytes.end(), initial.begin() + 0x801);
        unsigned n;
        check(bool(plan >> n) && n >= 3 && n < 32, "functions");
        for (unsigned i = 0; i < n; ++i) {
            unsigned entry, count;
            check(bool(plan >> entry >> count) && count <= 16, "function");
            Function fn{entry, Bytes(count)};
            for (auto &a : fn.params) check(bool(plan >> a) && a >= 0x801 && a < limit, "formal");
            functions.push_back(fn);
        }
        check(bool(plan >> n) && n && n < 512, "frame size");
        frame_cells.resize(n);
        for (auto &a : frame_cells) check(bool(plan >> a) && a >= 0x801 && a < limit, "frame address");
        divisionX = profile == "--division-x";
        if (divisionX && baseline) {
            check(functions.size() == 4 && bool(plan >> lowPush >> highPush >> remainder), "division sites");
            check(lowPush > functions[3].entry && highPush == lowPush+9 && highPush+2 < limit &&
                  initial[lowPush] == 0x48 && initial[highPush] == 0x48 &&
                  initial[highPush+1] == 0x68 && initial[highPush+2] == 0x68 &&
                  std::count(frame_cells.begin(), frame_cells.end(), remainder) == 1 &&
                  std::count(frame_cells.begin(), frame_cells.end(), remainder+1) == 1, "division packet");
        }
        if (loop) {
            check(functions.size() == 4 && bool(plan >> compare >> counter >> high), "loop bindings");
            check(compare >= 0x80d && compare + 2 < limit && initial[compare] == 0xcd, "counter compare");
            for (unsigned addr : {counter, high})
                check(std::count(frame_cells.begin(), frame_cells.end(), addr) == 1, "loop byte");
        }
        if (word_stack) {
            check(functions.size() == 5 && bool(plan >> mix_size) &&
                  (mix_size == 5 || mix_size == 6), "word frame sizes");
        }
        if (argumentCopy) {
            check(functions.size() == 5 && (mix_size || functions[4].params.size()==4), "copy bindings");
            if (entryAdd && !mix_size) {
                const auto &args = functions[3].params;
                check(args.size() == 4, "addition bindings");
                for (unsigned i = 0; i < 4; ++i) check(args[i] == args[0]+i, "addition formal order");
            }
            copySource = mix_size ? 0xc800 : functions[4].params[0];
            if (!mix_size) for (unsigned i=0; i<4; ++i)
                check(functions[4].params[i] == copySource+i, "formal order");
        }
        if (privateY) {
            check(functions.size() == 5 && bool(plan >> ySites[0] >> ySites[1] >> ySites[2]), "Y bindings");
            for (auto site : ySites) check(!site || (site >= functions[2].entry && site + 6 < limit), "Y site");
            if (mix_size) {
                for (auto site : ySites) check(bool(site) == baseline, "stack Y sites");
            } else check(ySites[1] && !ySites[2], "static Y sites");
        }
        if (privateWrites) {
            check(functions.size() == 5 && bool(plan >> state) && frame_cells.at(3) == state &&
                  frame_cells.at(4) == state + 1, "state binding");
            if (baseline) for (unsigned i = 0; i < (mix_size ? 3u : 1u); ++i) {
                unsigned site;
                check(bool(plan >> site) && site >= functions[i ? 4 : 2].entry && site + 5 < limit, "write site");
                writeSites[i] = site;
                const unsigned dest = i ? 0xc802 + 2 * i : state;
                for (unsigned b = 0; b < 2; ++b) {
                    const unsigned pc = site + 3 * b;
                    check(initial[pc] == (b ? 0x8e : 0x8d) && initial[pc + 1] == ((dest + b) & 255) &&
                          initial[pc + 2] == ((dest + b) >> 8), "old word store");
                }
            }
        }
        if (expression) {
            check(functions.size() == 5 && bool(plan >> reloadX >> restoredX >> scratch), "expression bindings");
            const unsigned leaf = functions[3].entry;
            check(reloadX > leaf + 4 && restoredX > reloadX && restoredX < functions[4].entry &&
                  initial[reloadX] == (mix_size ? 0xbe : 0xae) && initial[restoredX] == 0xaa, "expression sites");
            if (mix_size) check(mix_size == 6 && scratch == 4, "scratch offset");
            else check(scratch == frame_cells.at(15) && scratch + 1 == frame_cells.at(16), "scratch word");
            if (baseline) {
                repeatPush = reloadX - 3;
                scratchPush = reloadX + 9;
                check(initial[repeatPush] == 0x48 && initial[repeatPush - 1] == 0x68 &&
                      initial[scratchPush] == (mix_size ? 0xa8 : 0x48), "temporary save");
            }
        }
        if (wordLoop) {
            check(functions.size() == 5 && bool(plan >> bodyLow >> exitLow >> high >> counter), "word loop bindings");
            check(bodyLow >= functions[2].entry + 3 && bodyLow < exitLow && exitLow + 2 < limit, "word loop range");
            check(frame_cells.at(4) == high && frame_cells.at(5) == counter, "word loop cells");
            for (auto site : {bodyLow, exitLow}) {
                check(initial[site] == 0xad && initial[site + 1] == ((high - 1) & 255) &&
                      initial[site + 2] == ((high - 1) >> 8), "state low");
                if (baseline) check(initial[site - 3] == 0xae && initial[site - 2] == (high & 255) &&
                                    initial[site - 1] == (high >> 8), "state high");
            }
        }
        if (wordReturns) {
            check(bool(plan >> childPc >> outerPc >> state), "word return bindings");
            check(childPc >= functions[4].entry && childPc < functions[2].entry &&
                  outerPc >= functions[2].entry && outerPc < limit &&
                  state == frame_cells.at(3) && state + 1 == frame_cells.at(4), "word return range");
        }
        initial[0x3000] = 0x20;
        initial[0x3001] = functions[0].entry;
        initial[0x3002] = functions[0].entry >> 8;
        initial[0x3003] = 0x60;
    }

    unsigned run(const Bytes &inputs, const Bytes &outputs, unsigned status, unsigned base) {
        exits = indexedAccesses = fpReads = outerReads = childReads = comparisons = reloads = entries = localWrites = mixCalls = 0;
        highReads = addReads = copyCalls = copyReads = eliminated = checkpoints = scratchWrites = 0;
        running = false;
        std::copy(initial.begin(), initial.end(), memory);
        linkWrites = omitted = dummyReads = 0;
        std::copy(memory + 0xc804, memory + 0xc808, liveLocals.begin());
        resetCpu();
        clock = 0;
        std::copy(inputs.begin(), inputs.end(), memory + 0xc100);
        memory[256 + ((base + 1) & 255)] = 0xff;
        memory[256 + ((base + 2) & 255)] = 0xcd;
        std::copy(memory + 256, memory + 512, hw.begin());
        trace.calls.clear(); trace.returns.clear(); trace.ports.clear();
        trace.pushes.clear(); trace.states.clear(); trace.stack_frames.clear(); active.clear();
        reg.a = status ^ 0x56; reg.x = 0x9b; reg.y = status ^ 0xa7;
        physicalY = sharedY = reg.y;
        yEvents = spillEnd = 0;
        trace.saved.clear();
        reg.sp = base; setP(status); setPc(0x3000);
        unsigned start = 0, elapsed = 0;
        for (unsigned i = 0; reg.pc != 0xce00; ++i) {
            check(i < 1000000, "execution budget");
            pc = reg.pc; op = memory[pc]; sp = reg.sp; pushed = 0;
            check((pc >= 0x80d && pc < limit) || pc == 0x3000 || pc == 0x3003, "control");
            check(op != 0 && op != 0x40, "trap");
            if (wordLoop && (pc == bodyLow || pc == exitLow)) {
                check(!active.empty() && active.back().id == 2 && reg.x == memory[high], "carried X");
                check(memory[counter] == comparisons, "word counter");
                if (pc == bodyLow) ++comparisons;
                else ++exits;
            }
            if (loop && pc == compare) {
                check(reg.a == memory[counter] && reg.x == memory[high], "loop register");
                ++comparisons;
            }
            if (op == 0x20) {
                unsigned id = 0;
                while (id < functions.size() && functions[id].entry != word(pc + 1)) ++id;
                check(id < functions.size(), "unbound JSR");
                const auto &fn = functions[id];
                if (entryAdd && id == 3) {
                    const unsigned base = mix_size ? word(0xf9) : fn.params[0];
                    check(base <= 0xfffc && reg.x == memory[base+3] &&
                          (mix_size || reg.a == memory[base+2]), "addition input registers");
                }
                if (argumentCopy && id == 4) {
                    check(reg.a == memory[copySource+2] && reg.x == memory[copySource+3] &&
                          reg.y == (mix_size ? 8 : reg.a), "incoming argument registers");
                    ++copyCalls;
                }
                if ((expression || privateWrites || privateY || sharedLinks) && id == 3) ++mixCalls;
                trace.calls.push_back(id);
                for (auto a : fn.params) trace.calls.push_back(memory[a]);
                params += fn.params.size(); ++calls;
                if (entryMode || loop || wordReturns || indexedFrames || wordLoop || expression || privateWrites || privateY || sharedLinks) trace.states.push_back(cpu());
                if (nested) nestedFrame(id, true);
                if (mix_size) wordFrame(id, true);
                active.push_back({id, pc + 2, sp});
            }
            if (op == 0x60) {
                check(!active.empty() || pc == 0x3003, "RTS depth");
                check(stack(sp) == (active.empty() ? 0xcdff : active.back().address), "RTS payload");
                if (nested) nestedFrame(active.empty() ? 0 : active.back().id, false);
                if (mix_size) wordFrame(active.empty() ? 0 : active.back().id, false);
                trace.states.push_back(cpu());
            }
            if (privateY) predictY();
            running = true;
            stepInstruction();
            running = false;
            if (privateY) {
                check(physicalY == reg.y, "Y transition");
                if (pc == spillEnd) {
                    check(reg.a == trace.saved.back() && (getP() & 0x82) == ((reg.a & 128) | (reg.a ? 0 : 2)), "restored low and NZ");
                    spillEnd = 0;
                }
            }
            ++steps;
            // CMP overwrites the two flags which the removed LDA would set.
            if (loop && pc == compare) trace.states.push_back(cpu());
            if (expression && (pc == reloadX || pc == restoredX)) {
                check(!active.empty() && active.back().id == 3 && (pc == reloadX) == !(checkpoints & 1),
                      "expression checkpoint");
                ++checkpoints;
                trace.states.push_back(cpu());
                trace.stack_frames.push_back(memory[256 + ((reg.sp + 1) & 255)]);
            }
            if (wordLoop && (pc == bodyLow || pc == exitLow)) trace.states.push_back(cpu());
            if (op == 0x20) {
                check(pushed == 2 && reg.pc == functions[active.back().id].entry &&
                      reg.sp == ((sp - 2) & 255) && stack(reg.sp) == pc + 2, "JSR");
                if (active.back().id == 1) {
                    check(start == 0, "benchmark entered twice");
                    start = clock;
                }
            } else if (op == 0x60 && !active.empty()) {
                auto call = active.back();
                active.pop_back();
                if ((wordReturns || privateWrites) && call.id == 3) resultAX = reg.a | unsigned(reg.x) << 8;
                check(reg.pc == call.address + 1 && reg.sp == call.sp, "return target");
                trace.returns.push_back(call.id);
                if (call.id == 1) elapsed = clock - start;
            }
            if (reg.pc != 0xce00) peak = std::max(peak, (base - reg.sp) & 255);
        }
        if (divisionX) check(eliminated == (baseline ? 64 : 0), "division pushes");
        if (privateY) {
            check(!spillEnd && reg.y == sharedY && mixCalls == 3 * inputs[2], "final Y or mix count");
            check(yEvents == inputs[2] * (mix_size ? (baseline ? 5 : 0) : ySites[0] ? 4 : 1), "Y events");
        }
        if (sharedLinks) {
            check(mixCalls == 3 * inputs[2], "shared leaf count");
            check(linkWrites == (!argumentCopy && baseline && mix_size ? 2 * inputs[2] : 0), "saved link writes");
            if (reuseHigh)
                check(highReads == mixCalls, "high input observations");
            if (entryAdd)
                check(addReads == (baseline && !reuseHigh ? 4 : mix_size ? 3 : 2) * mixCalls, "addition reads");
            if (argumentCopy)
                check(copyCalls == inputs[2] && copyReads == (baseline && !entryAdd ? 4 : 2) * copyCalls, "copy reads");
        }
        check(active.empty() && start && elapsed && reg.sp == ((base + 2) & 255), "exit");
        check(std::equal(hw.begin(), hw.end(), memory + 256), "hardware journal");
        if (!(nested || loop || wordReturns || indexedFrames || wordLoop || expression || privateWrites || privateY || sharedLinks) || !(status & 8)) check(std::equal(outputs.begin(), outputs.end(), memory + 0xc110), "result");
        trace.states.push_back(cpu());
        trace.final_frames.clear();
        for (auto a : frame_cells) trace.final_frames.push_back(memory[a]);
        if (privateWrites) {
            check(mixCalls == 3 * inputs[2], "mix count");
            check(omitted == (baseline ? (mix_size ? 6 : 2) * inputs[2] : 0), "omitted store count");
            check(dummyReads == (mix_size == 6 ? 2 * inputs[2] : 0), "indexed store dummy count");
        } else if (expression) {
            check(mixCalls == 3 * inputs[2] && checkpoints == 2 * mixCalls, "expression calls");
            check(eliminated == (baseline ? (mix_size ? 1 : 2) * mixCalls : 0), "temporary push count");
            check(scratchWrites == 2 * mixCalls && fpReads == (mix_size ? (baseline ? 2 : 1) * mixCalls : 0),
                  "scratch and index count");
        } else if (wordLoop) {
            check(exits == 1 && comparisons == inputs[2], "word loop edges");
            check(reloads == (baseline ? comparisons + exits : 0), "word loop reload count");
        } else if (indexedFrames) {
            const unsigned slots = mix_size == 5 ? 4 : 10;
            check(mixCalls == 3 * entries && indexedAccesses == slots * mixCalls, "frame access count");
            check(fpReads == mixCalls * (baseline ? 2 * slots : mix_size == 5 ? 1 : 2), "FP read count");
        } else if (wordReturns) {
            check(childReads == (baseline ? entries : 0) && outerReads == 2 * childReads, "word reload count");
        } else check(reloads == (baseline ? entries : 0), "entry read count");
        if (nested) nestedSnapshot(0xc900);
        if (mix_size) appendFrame(256);
        cycles += elapsed;
        return elapsed;
    }

protected:
    peddle::u8 read(peddle::u16 addr) override {
        if (running && (wordCurrent || sharedLinks) && (addr == 0xc808 || addr == 0xc809))
            check(false, "saved link read");
        const auto value = ZeroPagePeddleMachine::read(addr);
        // Validate each of the original four loads or the candidate's
        // two retained loads by opcode, source byte, PC and sequence.
        // Leave all stores, calls and all unrelated reads in the journal.
        if (running && entryAdd && !active.empty() && active.back().id == 3) {
            const unsigned start = functions[3].entry + (mix_size ? 2 : 0);
            const unsigned base = mix_size ? word(0xf9) : functions[3].params[0];
            const bool oldEntry = baseline && !reuseHigh;
            const unsigned reload = start + (mix_size ? 13 : 10);
            if (reuseHigh && pc == reload && addr >= base && addr < base+4) {
                const unsigned slot = baseline ? 3 : 2;
                const unsigned code = baseline ? (mix_size ? 0xbe : 0xae) : (mix_size ? 0xb9 : 0xad);
                check(op == code && addr == base+slot && word(pc+1)+(mix_size ? reg.y : 0) == addr &&
                      reg.x == memory[base+3] && ++highReads == mixCalls, "retained high argument");
                if (baseline) return value;
            }
            if (pc >= start && pc < start+(oldEntry ? 15 : mix_size ? 12 : 9) &&
                addr >= base && addr < base+4) {
                struct Read { unsigned site, slot, opcode; };
                const unsigned adc = mix_size ? 0x79u : 0x6du;
                const Read before[] = {{0,1,mix_size ? 0xbeu : 0xaeu}, {3,0,mix_size ? 0xb9u : 0xadu},
                                       {7,2,adc}, {12,3,adc}};
                const Read stack[] = {{0,0,0xb9}, {4,2,adc}, {9,1,adc}};
                const Read direct[] = {{1,0,adc}, {6,1,adc}};
                const unsigned count = oldEntry ? 4 : mix_size ? 3 : 2;
                const auto &r = (oldEntry ? before : mix_size ? stack : direct)[addReads % count];
                check(pc == start+r.site && op == r.opcode && addr == base+r.slot &&
                      word(pc+1)+(mix_size ? reg.y : 0) == addr && value == memory[addr] &&
                      addReads/count+1 == mixCalls, "addition operand read");
                ++addReads;
                return value;
            }
        }
        const bool oldCopy = baseline && !entryAdd;
        if (running && argumentCopy && addr >= copySource && addr < copySource+4 &&
            pc >= functions[4].entry && pc < functions[4].entry + (oldCopy ? 18 : 12)) {
            const unsigned i = copyReads % (oldCopy ? 4 : 2);
            const bool oldStatic = oldCopy && !mix_size;
            const unsigned offset = i >= 2 ? 5-i : oldStatic ? 1-i : i;
            const unsigned site = i >= 2 ? 6+3*i : (oldStatic ? 3 : 6)*i;
            const unsigned load = i == 2 || (oldStatic && i == 0) ? 0xae :
                                  !oldCopy && mix_size ? 0xac : 0xad;
            check(!active.empty() && active.back().id == 4 && pc == functions[4].entry+site &&
                  addr == copySource+offset && op == load && word(pc+1) == addr &&
                  copyReads / (oldCopy ? 4 : 2) + 1 == copyCalls, "copy load");
            ++copyReads;
            return value;
        }
        if (running && privateWrites && mix_size && addr >= 0xc804 && addr < 0xc808) {
            const auto live = liveLocals[addr - 0xc804];
            if (op == 0x99) {
                // The NMOS STA abs,Y dummy fetch reads the old byte before
                // scratch replaces it. Bind the exact address and order.
                check(!active.empty() && active.back().id == 3 && word(0xf9) == 0xc800 && reg.y == 0 &&
                      word(pc + 1) == addr && addr == 0xc804 + (dummyReads & 1), "dummy scratch read");
                ++dummyReads;
                trace.ports.push_back((unsigned(addr) << 8) | live);
                return value;
            }
            check(value == live, "expired local read");
        }
        if (running && expression && mix_size && !active.empty() && active.back().id == 3 && addr == 0xf9) {
            check(op == 0xa4 && (pc == functions[3].entry || (baseline && pc == restoredX - 10)), "FP low load");
            ++fpReads;
        }
        if (running && indexedFrames && !active.empty() && active.back().id == 3) {
            if (addr == 0xf9 || addr == 0xfa) {
                check(baseline ? addr == 0xf9 + (fpReads & 1) : addr == 0xf9 && op == 0xa4, "FP read");
                ++fpReads;
            }
            if (addr >= 0xc800 && addr < 0xc900 && op != 0x91 && op != 0x99)
                verifySlot(addr);
        }
        // RTS fetches the following byte even if it is part of a frame
        // after relocation. Check the fetch independently of data traffic.
        if (running && (wordLoop || expression || privateWrites || privateY || sharedLinks) && op == 0x60 && pc != 0x3003 && addr == pc + 1) {
            check(!active.empty() && pc >= functions[active.back().id].entry && addr <= limit, "RTS sequential fetch");
            return value;
        }
        if (running && wordLoop && baseline && addr == high && (pc + 3 == bodyLow || pc + 3 == exitLow)) {
            // Only the first incoming X can differ. The back edge already
            // has the stored high byte even in the original program.
            check(op == 0xae && !active.empty() && active.back().id == 2 && reloads == comparisons &&
                  (comparisons ? reg.x == value : reg.x == 0), "old high reload");
            ++reloads;
            return value;
        }
        if (running && (wordReturns || indexedFrames || wordLoop || expression || privateWrites || privateY || sharedLinks)) {
            // Verify each eliminated load at its original PC against the
            // actual mix return, before excluding it from the read journal.
            if (wordReturns && baseline && pc == childPc && addr == 0xc804) {
                check(op == 0xad && active.back().id == 4 && childReads == entries - 1 &&
                      word(addr) == resultAX && reg.a == value && reg.x == memory[addr + 1], "child reload");
                ++childReads;
                return value;
            }
            if (wordReturns && baseline && (pc == outerPc || pc == outerPc + 3) && (addr == state || addr == state + 1)) {
                const bool highByte = pc == outerPc;
                check(active.back().id == 2 && word(state) == resultAX && addr == state + highByte &&
                      op == (highByte ? 0xae : 0xad) && outerReads == 2 * entries + !highByte, "caller reload");
                ++outerReads;
                return value;
            }
            if (addr >= 0x801 && addr < limit) {
                auto it = std::find(frame_cells.begin(), frame_cells.end(), addr);
                if (it != frame_cells.end())
                    trace.ports.push_back(0x3000000 | (unsigned(it - frame_cells.begin()) << 8) | value);
            }
        }
        if (running && addr >= 0xc100) {
            // Exclude just the proved redundant formal read from the old trace.
            if (entryMode && baseline && addr == 0xc802 && pc == functions[3].entry + (branch ? 0 : 2)) {
                check(op == 0xad && value == reg.a && !active.empty() && active.back().id == 3, "entry read");
                ++reloads;
                return value;
            }
            unsigned actual = addr;
            if (nested && (addr == 0xc806 || addr == 0xc807)) {
                check(!forwarded && op == 0x6d && !active.empty() && active.back().id == 3, "local read");
                actual += 6;
            }
            trace.ports.push_back((actual << 8) | value);
        }
        return value;
    }
    // The same leaf is entered with two different frame bases. Bind each
    // effective address to its slot, including both scratch stores.
    void verifySlot(unsigned addr) {
        constexpr unsigned offsets[] = {1, 0, 2, 3, 3, 2, 4, 5, 4, 5};
        const unsigned slot = offsets[indexedAccesses++ % (mix_size == 5 ? 4 : 10)];
        const unsigned fp = word(0xf9);
        check(addr == fp + slot && (fp >> 8) == (addr >> 8), "slot address");
        if (baseline) check(reg.y == slot, "indirect offset");
        else check(reg.y == (fp & 255) && word(pc + 1) == 0xc800 + slot, "page index");
    }
    void write(peddle::u16 addr, peddle::u8 value) override {
        if (running && wordCurrent && (addr == 0xc808 || addr == 0xc809))
            check(false, "unused link write");
        if (running && sharedLinks && (addr == 0xc808 || addr == 0xc809)) {
            const unsigned high = linkWrites & 1;
            check(!argumentCopy && baseline && mix_size && !active.empty() && active.back().id == 4 &&
                  word(0xf9) == 0xc800 && word(0xf7) == 0xc808 &&
                  pc == functions[4].entry + 2 + 5 * high && op == 0x8d &&
                  addr == 0xc808 + high && value == (high ? 0xc8 : 0), "saved link producer");
            ++linkWrites;
            ZeroPagePeddleMachine::write(addr, value);
            return;
        }
        if (running && privateWrites && baseline && addr >= 512) {
            for (unsigned i = 0; i < (mix_size ? 3u : 1u); ++i) {
                if (pc != writeSites[i] && pc != writeSites[i] + 3) continue;
                const unsigned b = pc != writeSites[i];
                const unsigned dest = i ? 0xc802 + 2 * i : state;
                check(!active.empty() && active.back().id == (i ? 4 : 2) && addr == dest + b &&
                      omitted % (mix_size ? 6 : 2) == 2 * i + b && (mixCalls - 1) % 3 == i &&
                      value == ((resultAX >> (8 * b)) & 255), "returned word store");
                ++omitted;
                ZeroPagePeddleMachine::write(addr, value);
                return;
            }
        }
        if (running && privateWrites && mix_size && addr >= 0xc804 && addr < 0xc808) {
            check(op == 0x99 && active.back().id == 3 && reg.y == 0 && word(pc + 1) == addr, "scratch reuse");
            liveLocals[addr - 0xc804] = value;
        }
        if (running && expression && !active.empty() && active.back().id == 3 &&
            pc > reloadX && pc < restoredX && addr >= 512) {
            const auto target = mix_size ? word(0xf9) + scratch : scratch;
            const bool highByte = scratchWrites & 1;
            check(addr == target + highByte && (mix_size ? op == 0x99 && reg.y == (word(0xf9) & 255) :
                  op == (baseline && highByte ? 0x8e : 0x8d)), "scratch store");
            if (baseline && !mix_size && !highByte) check(value == savedLow, "saved scratch byte");
            ++scratchWrites;
        }
        if (running && addr >= 256 && addr < 512) {
            check(addr == 256 + ((sp - pushed) & 255), "push address");
            if (op == 0x20) {
                check(pushed < 2 && value == uint8_t((pc + 2) >> (pushed ? 0 : 8)), "payload byte");
            } else {
                check((op == 0x48 || op == 0x08) && !pushed, "unknown hardware write");
                // Only exclude the two specifically bound temporary sites.
                // The individual hardware journal still records every write.
                if (divisionX && baseline && (pc == lowPush || pc == highPush)) {
                    const bool high = (eliminated & 1) != 0;
                    check(!active.empty() && active.back().id == 3 && op == 0x48 &&
                          pc == (high ? highPush : lowPush) && value == reg.a &&
                          value == (high ? memory[remainder+1] : memory[remainder] & 254),
                          "division push order or value");
                    ++eliminated;
                } else if (expression && baseline && (pc == repeatPush || (!mix_size && pc == scratchPush))) {
                    check(active.back().id == 3 && op == 0x48 && value == reg.a, "temporary push");
                    if (pc == repeatPush) check(memory[addr] == value, "re-pushed low byte");
                    else savedLow = value;
                    ++eliminated;
                } else if (privateY && baseline && !mix_size && pc + 6 == spillEnd) {
                    check(op == 0x48 && value == trace.saved.back(), "word push");
                } else trace.pushes.push_back((unsigned(addr) << 8) | value);
            }
            ++pushed;
            hw[addr - 256] = value;
        } else if (running && nested && addr >= 0xc800 && addr < 0xc900) {
            check(addr < (branch ? 0xc803 : 0xc812), "nested arena high water");
            if (addr == 0xc806 || addr == 0xc807) {
                check(!forwarded && !active.empty() && active.back().id == 3 &&
                      addr == 0xc806 + (localWrites & 1), "local store");
                ++localWrites;
            } else trace.ports.push_back(0x1000000 | (unsigned(addr) << 8) | value);
        } else if (running && (nested || wordReturns || indexedFrames || wordLoop || expression || privateWrites || privateY || sharedLinks) && addr >= 0xf7 && addr <= 0xfa) {
            trace.ports.push_back(0x1000000 | (unsigned(addr) << 8) | value);
        } else if (running && mix_size && addr >= 0xc800 && addr < 0xc900) {
            check(addr < 0xc810, "word arena high water");
            if (indexedFrames && !active.empty() && active.back().id == 3) verifySlot(addr);
            if (wordReturns || indexedFrames || wordLoop || expression || privateWrites || privateY || sharedLinks) trace.ports.push_back(0x1000000 | (unsigned(addr) << 8) | value);
        } else if (running && addr >= 0xc100) {
            check(addr >= 0xc110 && addr < 0xc116, "external write");
            trace.ports.push_back(0x1000000 | (unsigned(addr) << 8) | value);
        } else if (running) {
            if ((loop || wordReturns || indexedFrames || wordLoop || expression || privateWrites || privateY || sharedLinks) && addr >= 0x801 && addr < limit) {
                // Caller and helper may move by different distances.
                auto it = std::find(frame_cells.begin(), frame_cells.end(), addr);
                check(it != frame_cells.end(), "unbound static write");
                trace.ports.push_back(0x2000000 | (unsigned(it - frame_cells.begin()) << 8) | value);
            }
            check((addr >= 0x801 && addr < limit) || (addr >= (mix_size ? 0xf7 : 0xfb) && addr <= 0xfe), "unexpected RAM");
        }
        ZeroPagePeddleMachine::write(addr, value);
    }
};

int main(int argc, char **argv) {
    unsigned index = 0;
    try {
        const std::string profile = argc == 6 ? argv[5] : "";
        const bool writes = profile == "--writes-static" || profile == "--writes-stack";
        const bool expression = profile == "--expression-stack" || profile == "--expression-static";
        const bool word_loop = profile == "--word-loop-static" || profile == "--word-loop-stack";
        const bool word_stack = profile == "--word-current" || profile == "--reuse-high-stack" || profile == "--entry-add-stack" || profile == "--argument-copy-stack" || profile == "--shared-links-stack" || profile == "--private-y-stack" || profile == "--writes-stack" || profile == "--expression-stack" || profile == "--word-loop-stack" || profile == "--word-stack" || profile == "--word-returns" || profile == "--indexed-frames";
        const bool entry = profile == "--branch-entry" || profile == "--nested-entry";
        const bool loop = profile == "--loop-static" || profile == "--loop-stack";
        check(argc == 5 || profile == "--reuse-high-static" || profile == "--entry-add-static" || profile == "--argument-copy-static" || profile == "--division-x" || profile == "--shared-links-static" || profile == "--private-y-static" || writes || expression || word_loop || word_stack || profile == "--nested-stack" || profile == "--nested-current" || entry || loop,
              "expected old.prg new.prg bindings cases [--reuse-high-static|--reuse-high-stack|--entry-add-static|--entry-add-stack|--argument-copy-static|--argument-copy-stack|--division-x|--shared-links-stack|--shared-links-static|--private-y-static|--private-y-stack|--writes-static|--writes-stack|--expression-static|--expression-stack|--word-loop-static|--word-loop-stack|--word-stack|--word-current|--word-returns|--indexed-frames|--nested-stack|--branch-entry|--nested-entry|--loop-static|--loop-stack|--nested-current]");
        std::ifstream plan(argv[3]), cases(argv[4]);
        Machine old, next;
        old.load(argv[1], plan, word_stack, profile, false); next.load(argv[2], plan, word_stack, profile, true);
        unsigned count, width;
        check(bool(cases >> count >> width) && count && width <= 6 && width, "cases");
        Bytes input(4), output(width);
        unsigned faster = 0;
        for (; index < count; ++index) {
            unsigned status, sp;
            for (auto &b : input) check(bool(cases >> b) && b < 256, "input");
            for (auto &b : output) check(bool(cases >> b) && b < 256, "oracle");
            check(bool(cases >> status >> sp) && status < 256 && sp < 256, "status/SP");
            unsigned a = old.run(input, output, status, sp);
            unsigned b = next.run(input, output, status, sp);
            check(old.trace.calls == next.trace.calls, "typed arguments");
            check(old.trace.states == next.trace.states, "return registers or flags");
            check(old.trace.final_frames == next.trace.final_frames, "final static frames");
            check(old.trace.stack_frames == next.trace.stack_frames, "stack frame contents");
            check(old.trace == next.trace, "return order, pushes or ports");
            check(b <= a, "cycle regression");
            if (profile == "--reuse-high-static" || profile == "--reuse-high-stack")
                check(a-b == 12*input[2] && old.peak == next.peak, "retained high timing or stack");
            if (profile == "--entry-add-static" || profile == "--entry-add-stack")
                check(a-b == (word_stack ? 12 : 24)*input[2] && old.peak == next.peak, "addition timing or stack");
            if (profile == "--argument-copy-stack" || profile == "--argument-copy-static")
                check(a - b == 6 * input[2] && old.peak == next.peak, "copy timing or stack");
            if (profile == "--division-x") {
                // Includes the two-byte JSR from the test harness into main.
                check(old.peak == 10 && next.peak == 8 && b < a, "division depth or timing");
            }
            if (profile == "--shared-links-stack" || profile == "--shared-links-static") {
                check(a - b == (word_stack ? 12 * input[2] : 0), "link cycle delta");
                check(old.peak == next.peak, "link peak");
            }
            if (profile == "--private-y-stack" || profile == "--private-y-static") {
                check(next.peak <= old.peak, "Y stack peak");
                check(a - b == (word_stack ? 10 * input[2] : 3 * old.trace.saved.size()), "Y cycle delta");
            }
            if (writes) {
                check(a - b == input[2] * (word_stack ? 24 : 8), "private store cycle delta");
                check(old.peak == next.peak, "hardware peak");
            }
            if (expression) {
                check(a - b == input[2] * (profile == "--expression-stack" ? 66 : 60), "expression cycle delta");
                check(next.peak <= old.peak, "expression stack peak");
            }
            if (word_loop) {
                check(old.comparisons == next.comparisons && old.peak == next.peak, "loop count or stack peak");
                check(a - b == old.loopSaving(input[2]), "word loop cycle delta");
            }
            if (profile == "--indexed-frames") {
                check(old.entries == next.entries && old.entries == input[2], "adjust count");
                check(a - b == old.entries * old.indexSaving(), "indexed cycle delta");
            }
            if (profile == "--word-returns") {
                check(old.entries == next.entries && old.entries == input[2], "adjust count");
                check(a - b == 14 * old.entries, "word return cycle delta");
            }
            if (entry) {
                check(old.entries == next.entries, "entry count");
                check(a - b == old.entries * (profile == "--branch-entry" ? 4 : 6), "entry cycle delta");
            }
            if (loop) {
                check(old.comparisons == next.comparisons && old.comparisons > 0, "comparison count");
                check(a - b == 8 * old.comparisons - (profile == "--loop-stack" ? 4 : 0), "loop cycle delta");
            }
            faster += b < a;
        }
        std::string extra;
        check(!(cases >> extra) && !(plan >> extra), "extra records");
        std::printf("{\"pairs\":%u,\"improved\":%u,\"cycles\":[%llu,%llu],"
                    "\"instructions\":[%llu,%llu],\"calls_per_side\":%llu,"
                    "\"parameter_bytes_per_side\":%llu,\"peak_including_caller\":[%u,%u]}\n",
                    count, faster, (unsigned long long)old.cycles, (unsigned long long)next.cycles,
                    (unsigned long long)old.steps, (unsigned long long)next.steps,
                    (unsigned long long)old.calls, (unsigned long long)old.params, old.peak, next.peak);
    } catch (const std::exception &e) {
        std::fprintf(stderr, "case %u failed: %s\n", index, e.what());
        return 1;
    }
}
