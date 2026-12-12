# R302 · Keep the high byte in X and move loops ahead of helpers

Against [R301](INDEXED_FRAMES_R301.md), all four word images match
the combined assembly trial byte for byte. The [measurements](optimization/round302-word-loop-layout.json)
include named timings, hashes, memory footprints and the additional XOR controls.

| Workload | ABI | PRG bytes | Cycles | Fewer cycles |
|---|---|---:|---:|---:|
| Sum | Static | 318 → 309 | 3,384,736 → 3,340,768 | 1.30% |
| Sum | Stack | 391 → 384 | 4,232,608 → 4,188,416 | 1.04% |
| Expression | Static | 362 → 353 | 5,718,400 → 5,674,432 | 0.77% |
| Expression | Stack | 467 → 425 | 6,661,952 → 6,617,984 | 0.66% |
| XOR | Static | 254 → 247 | 1,356,379 → 1,311,385 | 3.32% |
| XOR | Stack | 358 → 358 | 2,009,128 → 2,009,128 | 0% |

The eight standard pairs total 8,120 → 8,053 PRG bytes and 106,275,647 →
106,099,551 cycles. All 896 word cases improved, with 13,812 ties and
zero regressions. XOR has a separate 225 inputs per profile including
the extra canonical case. Both direct controls were unchanged.

Loaded RAM falls by the PRG byte savings. Resident working bytes, distinct
zero-page bytes and stack peaks are unchanged. Sum and expression use 21
and 23 static working bytes or 13 with stack calls. Their software arena
still reserves 256 bytes with 14 and 16 bytes written respectively.

## How the compiler gets there

[Oscar64's loop register optimization](https://github.com/drmortalwombat/oscar64/blob/1a4bd50982a344c7726cd77745258796c3dd5cbb/oscar64/NativeCodeGenerator.cpp#L51243-L51308)
checks register facts on the incoming edges. The [ZeroPage pass](../src/codegen/tass64/word_loop_layout.zig)
can carry X even when INC leaves the counter in RAM. A single LDA #0
and two STA instructions preserve X and both counter writes. The last
store to the high byte must agree with X on initial entry and after
each iteration. The compare, optional SP publication and subsequent
low-byte loads must leave no intervening use of the changed flags.

This saves two cycles at initialization and four per removed LDX,
including the final exit. Stack sum also avoids one taken page crossing.
The compiler tries the shorter loop in place and with its function and
frame before the preceding private helpers. It keeps main fixed and
checks control flow, data ownership, address visibility, instruction
widths, branch distances and page costs at the final PCs. Only recognized
compiler padding can disappear. The expression stack image loses 35
padding bytes and seven instruction bytes. The XOR loop stays in place.
Modules, external bindings and exported helpers remain excluded.

## Verification

* Peddle compared 355,681 pairs, 12,787,107 calls and 47,876,162 argument
  bytes per side. All changed cases improved. The checker caught all 42
  corruptions and the installed compiler reproduced the results, plus
  45 images, assembly listings, labels and normalized maps. Seven alternate
  stack bases per workload improved all 3,136 cases.
* The static control passed 147,834 comparisons and five corruptions.
  The older R298 loop control reproduced 355,173 pairs and 21 corruptions.
  These suites overlap. See [replay instructions](../docs/testing.md#replaying-r302-word-loops).
* All 1,796 Zig tests, 46 Python tests and five report steps passed.
  Host emulation covered 247 language successes, 571 expected compiler
  failures, nine runtime failures and 109 smoke tests. All 362 corpus
  inputs and 853 module sidecars matched R301. The 319 comparable R137
  sources remain 9,198 bytes and 136,465 cycles below baseline. The R274
  allocation experiment remains provisional.
* All 552 tracked production artifacts stayed identical, including games
  and spreadsheet outputs. All 96 small demos and 74 section fixtures
  passed. VICE passed 180 checks across 20 normal IRQ launches, with all
  40 steps successful. This round demonstrates benchmark gains only.

## Next experiment

The [assembly trial](optimization/round302-expression-probe.py) removes
a redundant hardware stack round trip and writes each subtraction byte
directly to private scratch. Combined savings across 224 inputs reached
639,360 cycles and seven bytes for static expression, 703,296 cycles and
ten bytes for stack expression. These are separate from the compiler
measurements above. Moving the low store earlier needs an alias proof.
