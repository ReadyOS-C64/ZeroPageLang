# R299 · Carry the counter and running state through a loop

The compiler matches both PRG hashes predicted by the [R298
experiment](STACK_ENTRY_R298.md). Each branch benchmark below ran
the same 257 inputs. The first two rows are the explicit parameter
calling conventions in the main comparison.

| Branch variant | PRG bytes | Peddle cycles | Reduction |
|---|---:|---:|---:|
| Static | 294 → 285 | 1,512,045 → 1,413,189 | 6.54% |
| Software stack | 307 → 301 | 1,376,570 → 1,278,742 | 7.11% |
| Private static helper | 278 → 269 | 1,330,545 → 1,231,689 | 7.43% |
| Default static | 252 → 243 | 1,322,835 → 1,223,979 | 7.47% |

The explicit stack version costs 16 extra PRG bytes and uses 134,447
fewer cycles than explicit static. Both retained every call and
parameter store. Static and stack working storage remains 19 and 16
bytes respectively, with hardware peaks of 7 and 6 bytes. The native
checker includes two extra launcher bytes. The software arena remains
256 bytes with a three-byte write high water. Loaded RAM falls by
9 bytes for static and 6 for stack.

Across the original 14,708 cases in eight paired workloads, **514
improved and none slowed down**. The other seven pairs are byte exact.
Three stack source variants produced the same changed image. The two
private static variants are separate controls. All 552 production
artifacts including the two games and Spreadsheet matched R298. These
numbers measure ZeroPage against its previous release build.

## Method

[Oscar64's loop register wraparound](https://github.com/drmortalwombat/oscar64/blob/1a4bd50982a344c7726cd77745258796c3dd5cbb/oscar64/NativeCodeGenerator.cpp#L51243-L51308)
shows how a value delivered on the repeating edge can let the first
entry absorb work previously done every iteration. ZeroPage now walks
backwards from each edge to a store of the same owned byte. The proof
stops at clobbers, ambiguous memory, labels or calls. It starts fresh
from the returned state written by the caller, so it needs no assumption
about what the callee computes.

The final STA of the counter leaves its value in A. CMP will replace
NZ, including after a decimal increment. Static initialization already
leaves the initial value in A. Stack setup changes A, so the load moves
immediately before the loop label. The high state byte in X is available
along both incoming paths, surviving the test and the disjoint stack
restoration. The body and exit can both omit LDX. The same proof accepts
Y when its store and consumers satisfy the same constraints.

The compiler checks incoming references to the header, body and exit
independently. It checks flag consumers with all proposed removals marked,
rebuilds the image and verifies every retained instruction position,
branch reach, taken page cost and software-stack access and pointer
bounds. It excludes module, export, fixed placement, managed zero page,
assembly and memory observer cases. The pass has no workload names or
fixed frame addresses.

## Evidence

[Replay instructions](../docs/testing.md#replaying-r299-loop-carried-registers)
and [the full record](optimization/round299-loop-carry.json) include
per-input deltas, footprints, code and source hashes and adverse cases.

Each of the four branch variants ran 257 original, 69,632 additional
binary and 1,152 decimal-mode Peddle comparisons. Every pair improved,
including zero trips. The checker observes A and X at the actual CMP,
full state immediately after it, ordered writes to frames and scratch,
call and return registers, flags, arguments, stack pushes, return
payloads and ports. Every static run saves eight cycles per comparison.
The stack version keeps one four-cycle load per run. The 71,009 nested
stack controls were exact. All 21 damaged branch variants were caught.

The installed compiler reproduced all 45 checked builds and the complete
355,173-pair replay. The standard static and word stack checkers also
passed 147,834 and 139,968 pairs with ten adverse controls. The domains
overlap. The historical R298 decimal cases retain their original scope.

Seven of 362 host inputs improved, with 33 fewer PRG bytes and 1,532
fewer cycles across 356 timed cases. Five of the improvements came
from other control-flow and private-call fixtures. All 853 module
sidecars matched. The 319 same-source R137 cases now total 9,198
fewer PRG bytes and 136,465 fewer cycles. Preserve the two historical
source exclusions and treat provisional R274 allocations separately.

All 1,787 Zig tests, 46 Python tests and five report steps passed.
The host runner covered 247 language passes, 571 compile-time rejections,
nine runtime failures and 109 smoke tests. The assembler checked 96 demos
and 74 section fixtures. Both spreadsheet disk formats built. All 18
VICE launches passed with normal IRQs, covering 162 cases and 36 steps.
The R298 stack-entry replay also reproduced its original traces and faults.

## Next opportunity in the word calls

A [separate assembly trial](optimization/round299-word-probe.py) kept
the return word in A/X through two different paths. One moves the
Y restoration after a low SP update. The other delivers the first
child result directly into the second child's formals while preserving
the local stores. The expression trial reserves four extra padding
bytes to keep the loop on its existing page.

| Stack workload | PRG bytes | Cycles, 224 cases | Improved |
|---|---:|---:|---:|
| Word sum | 404 → 394 | 4,733,440 → 4,584,256 | 208 |
| Word expression | 473 → 467 | 7,706,240 → 7,557,056 | 208 |

The calibration verified results and sampled calls. The stricter
word checker detected the omitted read of the private local at
`$c804`. It needs a check for precisely that event and unchanged
remaining traffic. The full compiler proof and replay are pending.
These gains are excluded from R299.
