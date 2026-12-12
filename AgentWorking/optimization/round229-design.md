# R229: broader affine reductions in declared static functions

The existing affine reduction pass now accepts pure internal loops in explicitly
static functions and original left-associated repeated-index additions. This is
an optimizer coverage change; there is no new syntax, option or calling
convention. The unchanged first-class static/stack additions examples remain the
measurement inputs. R228 is the saved immediate baseline.

## Source and native proof

`affine_reduction.zig` recognizes `index + index + ... + bias` with two through
sixteen copies of the original word index. It walks the original expression;
it does not manufacture a multiplication AST. The original byte count, word
seed/index/total, zero initialization, unit increment, pure accumulation and word
return requirements remain. Reordered operands, casts, other terms and grouped
addition forms decline. Existing multiplication forms remain supported.

The native matcher requires every complete two-byte addition packet, including
its low/high operands and carry bridge. Existing loop isolation, storage
ownership/disjointness, control, native-image and layout checks still apply.
The established running-term fallback and closed parity-factored recipe are
shared. Growth remains bounded against the compact running-term recipe by128B
per kernel; the complete aggregate result must also meet image visibility,
separation and the application's declared image limit. Unsafe closed growth
falls back through the original shared implementation.

Explicit static policies remain retained ABI roots. Their real entries, calls,
full parameter/local allocations and word return contract stay. Every declared
policy and the default must be static. Stack arenas, modules/DLLs, placements
and public exports retain their guards. The new source/root admissions also
decline explicit CPU-register, hardware-stack or other physical observers using
the existing source observer audit. This matters because later optimization
may use a different caller-clobbered Y temporary. Old unconfigured multiplication
admission is unchanged; this round does not broaden its historical contract.

## Measured impact

Same256 runtime cases per source/compiler, independent wrapping arithmetic
oracles, actual six helper calls and complete original CLI images:

| Retained source | R228 PRG → R229 PRG | R228 cycles → R229 cycles |
| --- | ---: | ---: |
| Additions, static | 920 → 1037B | 15644288 → 6228096 |
| Additions, stack | 1178 → 1178B | 27344896 → 27344896 |
| Mixed comparison, static | 637 → 637B | 254294 → 254294 |
| Mixed comparison, stack | 693 → 693B | 276184 → 276184 |

Static additions use60.189% fewer cycles with117B more code/loaded RAM. Working
storage27B, additional hardware-stack peak4B and distinct ZP2B stay. Loaded RAM
is918→1035B. All16 count-one cases regress40cycles each; keep their individual
rows. The stack sibling retains256B arena capacity,11B observed write high-water,
2B loaded working storage,6B hardware peak and6 distinct ZP bytes. The mixed
comparison stack sibling retains its256B arena/4B high-water. This static/stack
gap includes different loop transformations; it is not a pure call-overhead
measurement. The third additions helper's eight self-doublings are still a
loop and are the next concrete recurrence opportunity.

All356 prior corpus images and350 host cycle rows remain exact. Both complete
Tic applications remain7677/7518B and Spreadsheet35058B, byte-for-byte unchanged
from R228. R228's measured renderer/startup gains remain prior history. The
original321-input cumulative series stays−6526B/−121991cycles. All30 existing
static/stack/default/real-call profiles have fresh7070 Peddle cases with exact
images and metrics;103module/placement PRGs,818 sidecars and117 archived source
inputs remain unchanged. No new permanent benchmark source was added.

## Verification and limits

1550 Zig tests/report checks, full host suite (241 pass,571 compile-fail,
9 runtime-fail,109 smoke),74 section round-trips and2048 matched ABI benchmark
executions pass against the final normal source-bound compiler `c91da60a…`.

The independent original frontend inventory verifies source types, all explicit
policies and six original caller prefixes. The native binding compares complete
assembly/data outside the two changed loops, all allocation identities/sizes,
and actual per-image addresses.74240 full original program pairs execute445440
real helper calls per phase and2672640 physical parameter bytes per phase.
Coverage includes every65536word seed at count1,16 word edges at every byte
count, and32 binary flag contexts over16 word/nine count edges with four
rotating hardware SP positions. Source/native numeric outputs, retained data,
all ZP bytes, full program CPU and every helper entry CPU agree.

Changed helper return Y differs293760 times and is explicitly caller-clobbered;
all other boundary bits agree. The unchanged third helper's full return CPU
agrees. The initial stricter raw-Y trial is retained. All ordered hardware
events and the full hardware page agree after independently verifying each
actual JSR/RTS return byte and representing it by source call ordinal/byte.
Actual PHA/PLA payloads, caller stack, readonly inputs, twelve ordered output
stores, code and write bounds remain checked. No mid-execution register, input
or source substitution occurs. This is binary-mode proof, not decimal or IRQ
timing equivalence. The large QA cycle pool is not a representative speed score.

Five original-source controls (physical Y observer, hardware-page observer,
public export, full-word count and nonunit step) retain exactly the R228 image.
Corrupting an actual emitted ADC immediate is rejected by the full-source native
harness. Four normal-IRQ VICE runs cover both old/new static additions, current
stack additions and both-order comparison:43 independent cases/eight steps.
Unchanged complete applications use their R228 interactive proof plus fresh
exact-image controls; no new whole-application speedup is claimed.

## Next work by impact for effort

Broaden the remaining original self-doubling temporary form, preserving complete
source storage and zero-trip/final value availability. Measure the actual third
helper before choosing a recipe. Then carry recurrence or direct-word operand
work into declared stack frames with actual FP, capacity/trap, full parameter
and raw call/return proof. In parallel in the plan, retain drawCell's repeated
offset/address work as the next complete-application consumer of safe regional
coverage. Prefer an emitted/measured improvement to more unconsumed analysis.

Frozen record: `optimization/round229-declared-static-affine.json`; compiler
promotion and fresh installed CLI equivalence are recorded separately in
`build/opt-after/round229/installation.json`. No commits or subagents.
