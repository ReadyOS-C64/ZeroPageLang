# R300 · Forward word returns into private stack calls

The compiler produced both PRGs predicted by the [R299 experiment](LOOP_CARRY_R299.md).
Each row covers the same 224 seed and count combinations. The
[measurements](optimization/round300-word-returns.json) include hashes,
individual timings, memory use and the separate call replays.

| Workload | ABI | PRG bytes | Peddle cycles | Cycle reduction |
|---|---|---:|---:|---:|
| Word sum | Static | 318 | 3,384,736 | 0% |
| Word sum | Stack | 404 → 394 | 4,733,440 → 4,584,256 | 3.15% |
| Word expression | Static | 362 | 5,718,400 | 0% |
| Word expression | Stack | 473 → 467 | 7,706,240 → 7,557,056 | 1.94% |

Each stack program executes 10,656 iterations. The outer call saves eight
cycles and the inner call saves six per iteration. The zero-count cases
take the same time. Loaded RAM falls by 10 and 6 bytes respectively.
Both retain 13 bytes of working storage, four stack pointer bytes in
zero page and a 256-byte arena. The arena write high water stays at 14
and 16 bytes, and hardware stack peaks stay at 9 and 10 bytes.

Across the eight original static and stack pairs, 416 of 14,708 cases
improved and none regressed. The other 14 images match R299 exactly.
All 552 production artifacts including both games and the spreadsheet
remain byte identical. These are incremental ZeroPage measurements.

## How it works

[Oscar64 resets register facts at a call](https://github.com/drmortalwombat/oscar64/blob/1a4bd50982a344c7726cd77745258796c3dd5cbb/oscar64/NativeCodeGenerator.cpp#L3826-L3848).
ZeroPage starts with the A/X bytes produced by the actual return and
uses the following stores to establish equality with memory. The same
callee runs at two frame bases. Each call site must prove its own FP
and SP, the matching private source and machine calls, and a compatible
word parameter. The proof rejects exported targets, module bindings,
external observers and ambiguous entries.

* The outer caller stores both result bytes as before. LDY and STY
  publish the next low SP byte, freeing A/X to initialize both formals.
  The original immediate Y value is restored before use. The next
  consumer must replace NZ.
* The inner caller retains both local stores. If the intervening guard
  labels have no incoming edges, the next formal can take A and X
  directly. Both A and NZ must be dead after the high-byte store.

The final layout reruns the pointer proof and verifies retained PCs and
branch costs. In the expression image, four bytes of the ten instruction
bytes saved become padding. The exit branch's following PC stays at
$0900. Charging for a crossing from the opcode address would be wrong.

## Evidence

The [Peddle replay](../docs/testing.md#replaying-r300-word-returns)
checked 142,272 pairs with 5,908,544 real calls and 22,353,728 typed
parameter bytes per side. It verified each of the three removed loads
against the actual return word at its original instruction. The checker
compared remaining arena and bound frame accesses, SP/FP writes, register
and status snapshots, return payloads, stack contents and I/O. It caught
11 damaged programs, including a changed baseline load and incorrect
Y restoration. The installed compiler matched all 45 checked images,
assembly, labels and normalized maps and repeated the same proof.

The static replay covered 147,834 pairs and five adverse controls. The
historical loop replay used R298 as its first image and R300 as its
second. All 355,173 results, image hashes and case bindings matched R299,
and 21 corruptions failed. These checks overlap the primary timing grid.

All 362 host inputs and 853 module sidecars matched R299, including the
356 timed inputs. The 319 same-source R137 comparisons remain at 9,198
fewer PRG bytes and 136,465 fewer cycles, with two source exclusions.
Keep provisional R274 allocations separate.

All 1,790 Zig tests, 46 Python tests and five report steps passed.
The host suite verified 247 language passes, 571 expected compile
failures, nine expected runtime failures and 109 smoke cases. The
assembler checked 96 demos and 74 section fixtures. Both spreadsheet
disk formats built. VICE passed 162 cases across 18 launches with
normal interrupts and all 36 steps completed without degradation.

## Next opportunity in shared stack frames

[Oscar64's absolute indexed loads](https://github.com/drmortalwombat/oscar64/blob/1a4bd50982a344c7726cd77745258796c3dd5cbb/oscar64/NativeCodeGenerator.cpp#L7397-L7420)
suggest a way to handle a varying frame base. Both observed FP values
share a high byte. Load the low byte in Y once, then access each slot
with absolute Y indexing. LDX can load the high byte directly. In the
expression helper, TAY destroys the index, so reload Y before the stores
and restore the required Y value before the final PLA.

| Assembly trial | PRG bytes | Peddle cycles |
|---|---:|---:|
| Sum, first addition | 394 → 391 | 4,584,256 → 4,232,608 |
| Expression, first addition | 467 → 467 | 7,557,056 → 7,205,408 |
| Expression, both input loads | 467 → 467 | 7,557,056 → 6,949,664 |
| Expression, loads and local accesses | 467 → 467 | 7,557,056 → 6,661,952 |

Each [trial](optimization/round300-index-probe.py) improved 208 of 224
cases with no slowdowns. All expression variants compare with R300
independently and retain the loop entry address. These are experimental
results with sampled call validation. Compiler admission, exhaustive
differential checks and VICE coverage of the indexed code remain open.
