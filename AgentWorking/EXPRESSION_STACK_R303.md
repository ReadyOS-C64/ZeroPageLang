# R303 · Eliminate intermediate word saves

The compiler reproduced both [R302 trial binaries](WORD_LOOP_LAYOUT_R302.md)
exactly. Across the original 224 inputs per expression workload, each
nonzero count ran faster. The 16 zero counts per ABI tied.

| Expression metric | Static before → after | Stack before → after |
|---|---:|---:|
| Cycles | 5,674,432 → 5,035,072 | 6,617,984 → 5,914,688 |
| Cycle reduction | 11.27% | 10.63% |
| Instructions | 1,683,744 → 1,459,968 | 2,068,928 → 1,781,216 |
| PRG bytes | 353 → 346 | 425 → 415 |
| Loaded RAM | 351 → 344 | 423 → 413 |
| Additional hardware stack peak | 11 → 10 | 10 → 10 |
| Resident working bytes | 23 → 23 | 13 → 13 |
| Distinct zero-page bytes | 2 → 2 | 6 → 6 |

The stack version still reserves 256 bytes and writes up to 16. The
[measurements](optimization/round303-expression-stack.json) include the
individual timings, ABI controls, alternate placements and native replay.

## Proof and cost

[Oscar64's register equality check](https://github.com/drmortalwombat/oscar64/blob/1a4bd50982a344c7726cd77745258796c3dd5cbb/oscar64/NativeCodeGenerator.cpp#L28493-L28504)
stops at a write that could break equality between A and X. The
[ZeroPage pass](../src/codegen/tass64/expression_stack.zig) proves a
similar fact across a hardware stack temporary. When the low byte is
already pushed, TAX, PLA, PHA and TXA just round-trip the low byte and
restore the high byte to A. The following PHA needs only A. The next
LDX must overwrite X and NZ without consuming X. Removing those four
instructions saves 11 cycles per call.

A separate forwarding rule writes each immediate arithmetic result
straight to the private low or high scratch slot. It preserves carry
and the order of ADC or SBC operations, including decimal mode. The
high operand must be immediate so it cannot read the new low byte.
PLA and TAX kill the temporary A, X and NZ results. Static scratch
must be one ordinary two-byte compiler object. The indexed version
proves Y is still FP low, checks both effective addresses against the
planned scratch slot and rules out page wrap. This saves another nine
or eleven cycles per call. Three calls per iteration give 60 or 66
cycles saved. No helper, argument or return is removed.

The pass shares R302's final layout check. Every surviving instruction
maps back to its original line even when a store moves. Recompute branch
reach, page costs, ownership and stack bounds after assembly edits.
External roots, modules, observers and ambiguous operands block the pass.

## Verification

* Eight static and stack pairs covered 14,708 cases. There were 416
  improvements, 14,292 ties and zero regressions. The aggregate fell
  from 106,099,551 to 104,756,895 cycles and 8,053 to 8,036 PRG bytes.
  The four extra XOR profiles and all 552 production artifacts matched
  R302. No application gain is claimed.
* [Peddle replay](../docs/testing.md#replaying-r303-expression-stack)
  passed 142,272 pairs including decimal callers. 141,952 improved.
  The checker compared 5,908,544 calls and 22,353,728 argument bytes
  per side, detected 24 corruptions and reproduced the proof with the
  installed compiler. All 45 installed images, listings, labels and
  normalized maps matched. The overlapping static suite passed 147,834
  pairs and five faults. Historical loop controls passed 355,173 pairs
  and 21 faults.
* At seven alternate stack bases, all 3,136 word cases were equal or
  faster. Expression saved ten bytes at four bases, four at $c8f2 and
  zero at $c8f3 and $c8f6. The latter two retain their indirect code.
* The 362 host inputs and 853 module sidecars matched R302. The 319
  comparable R137 inputs remain down 9,198 bytes and 136,465 cycles.
  The inherited R274 allocation experiment remains provisional.
* The ReleaseSafe suite passed 1,799 Zig tests. All 46 Python tests,
  five report steps, 96 demos, 74 section fixtures and both spreadsheet
  disk formats passed. VICE ran 20 normal IRQ plans with 180 cases and
  40 successful steps. The host suite included 247 language successes,
  571 expected compiler failures, nine runtime failures and 109 smoke
  cases.

## Next experiment

The [private-write trial](optimization/round303-word-writes-probe.py)
preserves the physical arguments and final loop state. Skipping the
intermediate state store saves six bytes and 85,248 cycles in each of
the four word profiles. Removing two more stack local writes brings
each stack saving to 18 bytes and 255,744 cycles. These estimates
require a proof of private lifetime across calls and slot reuse.
