# R153: fixed RAM accesses beside explicit static ABI roots

Standalone programs with entirely static calling policies can now use literal
pointer access lowering, fixed word loads and the three fixed-store selections.
Explicit entries retain their labels, complete frame shape, pointer cells and
initializer stores. The proof checks that literal initialization dominates each
access and that no other code accesses the cell or enters the initialized suffix.
The surrounding memory/control closure still applies. Stack/auto policies,
configured software stacks, modules, placements, additional exports and unknown
or observable memory domains keep their existing fallback.

The first IO-only eligibility experiment changed no benchmark output: the
preceding literal-pointer pass also rejected ABI declarations, so no fixed
packets reached the later passes. The final implementation includes that
prerequisite. Its root cells remain allocated and initialized; private cells
retain the existing pruning behavior. A forwarded low byte cannot accidentally
absorb an explicit root's initializer into a removed access packet.

| Runtime-input workload | R152 → R153 PRG bytes | R152 → R153 aggregate cycles | Fewer cycles |
| --- | ---: | ---: | ---: |
| Static branching, 257 cases | 353 → 341 | 1,587,502 → 1,576,451 | 0.70% |
| Static leaf, 225 cases | 310 → 299 | 1,835,545 → 1,826,995 | 0.47% |
| Static nested, 225 cases | 432 → 421 | 3,727,722 → 3,719,172 | 0.23% |
| Stack branching, 257 cases | 363 → 363 | 1,699,697 → 1,699,697 | 0% |
| Stack leaf, 225 cases | 326 → 326 | 1,974,905 → 1,974,905 | 0% |
| Stack nested, 225 cases | 561 → 561 | 5,664,921 → 5,664,921 | 0% |

This saves 34 PRG bytes and 28,151 measured cycles across the three static
profiles. Savings are at the input/output boundary: 43 cycles per branching
call and 38 per leaf/nested call. Their loop bodies are unchanged. Code-size
reductions are 3.40%, 3.55% and 2.55%; this is not a large loop-speed improvement.
Working RAM remains 27/25/35 bytes, timed ZP remains two bytes and lifecycle
hardware peaks remain 7/5/7. Stack reservation, written tails, all ZP footprints
and stack image bytes match. Six default-entry controls also reproduce R151.
No source policies, ABI declarations or optimizer flags changed.

Four dedicated explicit-static transfer kernels shrink from 114 bytes to
102/104/103/104 bytes. They save 46–48 cycles per call while retaining their
pointer locals and initialized values. Native tests cover every 16-bit input,
both decimal modes and varied initial registers, flags and hardware SP. Cells
start nonzero before each call. All 524,288 paired calls reproduce A/X/Y/P/SP,
returned/stored words, live caller RAM and owner-relative non-code storage.
Input read order includes the exact crossing dummy read; only the two proven
ordinary-RAM output dummy reads disappear, with low/high writes kept in order.
The sole inactive former spill byte is checked before normalization.

Five new unit tests cover explicit-entry outputs, live Y/NZ, page crossings,
observer/alternate-entry barriers, stack/auto fallback, all store selections,
and retained pointer cells with both ordinary and forwarded-low initialization.
The positive load/store and literal-pointer tests fail before implementation.
Final verification passes 1,069 Zig tests, 14 report tests, all 1,414 primary
native benchmark cases, the full 223 language-pass / 571 compile-fail / nine
runtime-fail / 109 smoke host suite and all 74 assembler/section checks.
One focused VICE plan verifies the real optimized crossing input/output bytes.
Its first attempt failed in the harness's expected-byte parser because `ff80`
was written without a separating space; `ff 80` passes. Both attempts are kept.

All 338 earlier corpus binaries, timings, non-code section shapes, label-based
physical ZP maps and declared memory layouts match. All 103 module/placement
controls and 818 saved sidecars/disk artifacts match. The original 321-program
R137–153 cumulative history therefore remains −2,183 bytes / −30,408 cycles;
new runtime calling profiles are separate. Relative to their R151 starting
point, leaf/nested use 6.98%/3.55% fewer cycles and 15 fewer PRG bytes each.

Evidence is frozen in `AgentWorking/optimization/round153-*`; full logs,
paired artifacts, native sources and the failed harness-format attempt remain
in `build/opt-after/round153/`. The source patch includes all three optimizer
files and their tests. The native proof uses exact compiler-produced entries,
not manually substituted optimized instructions.

Next audit word-Y bridge eligibility independently. The measured static loop
bodies still save low words on the hardware stack; replacing those saves with
Y requires the existing overwritten-flags and outgoing-Y proof at every
explicit native boundary. Then prioritize runtime byte-bound induction and
parameter/scratch traffic, rather than repeatedly tuning this already-small
port boundary. MMIO/REU effects and external/module layouts remain separate
proof obligations.
