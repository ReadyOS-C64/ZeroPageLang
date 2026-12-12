# R301 · Index private stack frames on a shared page

Both new stack binaries match the [R300 assembly trials](WORD_RETURNS_R300.md)
byte for byte. The [history](optimization/round301-indexed-frames.json)
includes all case timings for the changed profiles, hashes, stack and RAM
measurements, extra arena placements and the separate tests below.

| Word workload | ABI | PRG bytes | Cycles over 224 inputs | Fewer cycles |
|---|---|---:|---:|---:|
| Sum | Static | 318 | 3,384,736 | 0% |
| Sum | Stack | 394 → 391 | 4,584,256 → 4,232,608 | 7.67% |
| Expression | Static | 362 | 5,718,400 | 0% |
| Expression | Stack | 467 → 467 | 7,557,056 → 6,661,952 | 11.84% |

Stack overhead relative to static dropped from 35.44% to 25.05% for sum
and from 32.15% to 16.50% for expression. The three calls per iteration
save 33 and 84 cycles respectively. Each stack version still uses 13
resident working bytes, six distinct zero-page bytes and a 256-byte
software stack. The sum and expression write high water stays at 14 and
16 bytes and the additional hardware peaks at 9 and 10 bytes. Loaded RAM
drops from 392 to 389 bytes for sum and stays at 465 for expression.

## From indirect to absolute indexed access

[Oscar64's indexed loads](https://github.com/drmortalwombat/oscar64/blob/1a4bd50982a344c7726cd77745258796c3dd5cbb/oscar64/NativeCodeGenerator.cpp#L7397-L7420)
combine the known part of an address with an index register. ZeroPage
already handles a single fixed FP. The new [pass](../src/codegen/tass64/indexed_stack_frames.zig)
uses Y for the varying low byte when the same function receives several
frame bases. A frame slot at offset 1 can use LDX $c801,Y for both
$c800 and $c80a. This saves the transfer to X when the next load
overwrites A. Every slot must stay inside the private frame and page,
including the NMOS indexed store dummy read.

The proof starts at main with unknown machine state. For this pass
ADC and SBC produce unknown values and arithmetic flags so decimal
callers cannot silently prune a path. An uninterrupted run tracks
original Y offsets, NZ demand, direct transfers and hardware pushes.
TAY ends the first run in the expression helper. A fresh LDY restores
the index before the scratch stores, and LDY #4 reproduces the final Y
before PLA. The pass preserves all data accesses in order. It rejects
external observers, exported helpers and module bindings.

The cost model charges for longer operands and retained Y setups.
It can spend earlier savings in the same function on a profitable
later sequence. The final proof checks PCs, each retained access,
both pointer ranges, branch reach and page costs. Five saved expression
bytes become padding to keep the exit branch's next PC at $0900.

## Verification

* Across 14,708 cases in eight paired workloads, 416 improved with
  zero regressions. Fourteen of 16 benchmark images matched R300.
  All 552 production artifacts including both games and the spreadsheet
  were unchanged. These gains apply to the stack benchmarks.
* The [word replay](../docs/testing.md#replaying-r301-indexed-frames)
  checked 142,272 pairs with 5,908,544 calls and 22,353,728 parameter
  bytes per side. The checker verified the effective address of each
  slot, FP reads, pointer writes, typed arguments, CPU state, I/O and
  stack journals and caught 20 damaged images. The installed compiler
  reproduced the replay and 45 binaries, listings, labels and normalized
  maps. The static replay passed 147,834 pairs and five corruption tests.
  The historical R298 loop control matched R299 across 355,173 pairs
  and 21 corruptions. These domains overlap.
* Replacing the arena base in both stack sources with $c300, $c487,
  $ca31, $c8f0, $c8f2, $c8f3 and $c8f6 produced 3,136 additional
  binary-mode Peddle comparisons. Of these, 2,080 improved and none
  regressed. At $c8f2 the expression helper saves 607,392 cycles by
  changing only the safe first run. At $c8f3 and $c8f6 both images
  match their relocated R300 counterparts.
* All 362 host inputs including 356 timed cases and 853 module sidecars
  matched R300. The common 319 sources still total 9,198 fewer PRG
  bytes and 136,465 fewer cycles than R137. Retain both historical
  source exclusions and keep provisional R274 allocations separate.
* All 1,793 Zig tests, 46 Python tests and five report steps passed.
  Host checks covered 247 language passes, 571 compile rejections,
  nine runtime failures and 109 smoke cases. The assembler verified 96
  demos and 74 section fixtures. Both spreadsheet disk formats built.
  All 18 VICE launches with normal interrupts passed 162 cases and 36
  steps with no degraded steps.

## Next experiment

The [assembly probe](optimization/round301-loop-order-probe.py) measured
carrying the high byte of state in X across the loop and moving the
loop function ahead of its helpers. LDA #0 and two stores initialize
the counter without clobbering X. The repeated edge supplies X from
the final state store. Reordering alone recovers 35 bytes in the stack
expression image and two in each static image. Combined results follow.

| Word workload | ABI | PRG bytes | Cycles over 224 cases |
|---|---|---:|---:|
| Sum | Static | 318 → 309 | 3,384,736 → 3,340,768 |
| Sum | Stack | 391 → 384 | 4,232,608 → 4,188,416 |
| Expression | Static | 362 → 353 | 5,718,400 → 5,674,432 |
| Expression | Stack | 467 → 425 | 6,661,952 → 6,617,984 |

The probe checked results and sampled calls. Compiler admission, full
differential verification and VICE remain open for this experiment.
