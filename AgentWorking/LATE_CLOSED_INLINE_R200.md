# R200: late inlining of private helpers with internal branches

R200 installs compiler `9436dbae1160c933969eafd3314e5bc9ceee6022bcf5722f43f849f82c2e2789`.
The exact prior production baseline is R198 final compiler
`169e24fcffd8726e887f3c169617ea3dacbe530a27eb6510d98faa2e1e2fc32e`.
R199 changed comparison evidence, not the compiler. The existing first-class
memory and calling-convention examples remain unchanged.

After arithmetic and dead-result cleanup, a private helper can be small enough
to inline even though the early pass could not fit its original body. The late
pass also admits a closed internal branch/loop graph. It moves the single body,
retains its original labels and source publications, and deletes exactly one
JSR and its final RTS. Each executed pair saves 12 nominal NMOS cycles and four
PRG bytes. Code placement can change other page-crossing costs.

## Calling benchmarks

These are the original runtime-input profiles, measured against the same R198
inputs. Each row aggregates its existing protocol cases. Both conventions stay
in the analysis; this initial pass applies to private static helpers.

| Profile | PRG before → after | Cycles before → after | Lifecycle hardware peak |
| --- | ---: | ---: | ---: |
| Static branch | 310 → 310 | 1,338,769 → 1,338,769 | 6 → 6 B |
| Static leaf | 230 → 226 | 955,525 → 952,825 | 4 → 2 B |
| Static nested | 293 → 289 | 1,930,261 → 1,801,813 | 6 → 4 B |
| Stack branch | 342 → 342 | 1,551,624 → 1,551,624 | 6 → 6 B |
| Stack leaf | 277 → 277 | 1,465,215 → 1,465,215 | 6 → 6 B |
| Stack nested | 389 → 389 | 3,113,551 → 3,113,551 | 8 → 8 B |

Nested static improves **6.654%** in cycles; leaf improves about **0.283%**.
The nested helper is called per iteration; the other leaf savings remove one
call per protocol execution. Count-zero nested cases retain identical cycles.

Four other static leaf controls and the direct static XOR profile also save
four bytes and 2,700 aggregate cycles apiece: default entry 200 B/1,072,465 cycles,
expression chain 234 B/1,017,145, addition control 274 B/1,239,645, masked input
273 B/1,196,765, and direct XOR 265 B/1,151,736. Together with primary leaf and
nested, seven of 20 profiles change; the other 13 retain exact PRG/assembly/labels.
All 4,628 current protocol executions per compiler pass. The complete matrix,
including every stack counterpart, remains in the JSON record.

## Memory and broader corpus

No static frame, formal width, data byte, zero-page claim or software-stack
reservation is removed. Primary static working RAM stays 26/19/25 B for
branch/leaf/nested; stack working RAM stays 24/19/19 B. These working counts
exclude the stack variants' separately reserved 256-byte software arena.
Primary static profiles still touch two distinct lifecycle zero-page bytes;
stack profiles still touch six. Stack written high-water marks stay 3/4/17 B.
Seven changed benchmark lifecycle hardware peaks decrease by two bytes.
Direct-entry proof peaks exclude the outer caller and are two bytes lower;
those proof counters must not be substituted for lifecycle measurements.

Across the same 345 corpus inputs, 21 PRGs shrink by **164 bytes** altogether.
The corpus saves **20,114 measured cycles net**: 22,452 removed call/return
cycles, offset by 2,338 extra branch-page cycles; indexed-page delta is zero.
All data geometry and initial contents remain exact. The saved 103 module/
placement control PRGs and 818 module/disk sidecars remain identical.

Two real regressions remain visible:

| Fixture | Removed call cycles | Branch-page cost | Net cycle change |
| --- | ---: | ---: | ---: |
| Integration tic-tac-toe | −624 | +1,262 | **+638** |
| Zero-page tic-tac-toe | −624 | +1,000 | **+376** |
| Scalar tic-tac-toe | −624 | +55 | −569 |

Each shrinks four bytes. No source profile or size total hides these cases.
The common 321 unchanged-input programs since R137 now total **5,995 fewer PRG
bytes and 97,744 fewer measured cycles**. This sum spans different fixtures and
execution budgets; it is not a universal speedup percentage.

## Admission and ABI constraints

The early inliner and its balanced stack packets retain their existing path.
The new late API runs after dead CPU result elimination. It admits only one
physical caller, one final RTS, unique internal labels and closed direct
branches/jumps. External entries, address-taken interior labels, recursion,
other calls/returns, PHA/PLA/PHP/PLP, SP/mode operations, unknown source events
and inline assembly reject. Caller branch growth is reserved conservatively
without spending bytes deleted from an unrelated section.

Explicit function policies remain retention roots. Public/exported entries,
module/DLL settings, placements, software-stack configurations and image/native/
hardware observers retain their guards. Effective first-class frame policy is
checked. No source artifact, compiler flag, public calling convention, register
return mask or parameter width is introduced or relaxed.

## Verification and its limits

- 1,381 Zig tests, 14 report tests and 173 targeted tests pass.
- Full host suite passes: 230 language, 571 compile-fail, nine runtime-fail and
  109 smoke cases. Section-marker stripping retains exact bytes for 74 fixtures.
- Seven changed source domains execute **487,424 fresh paired cases**. Every
  retained instruction checks raw A/X/Y/P; SP may differ by precisely the active
  deleted two-byte return frame. Actual data events, source register publications
  and complete word snapshots at real/logical boundaries remain checked.
  Totals: 179,590,144 paired instructions, 21,159,936 actual source-byte checks
  and 34,979,840 full-word boundary checks. No shadow supplies CPU state.
- Each erased JSR/RTS executes physically in the old machine. Its exact return
  addresses and two hardware cells are validated. Common calls retain their own
  return identities; permissions expire on writes and do not excuse real reads.
  The known unused free-SP dummy read retains its event. Four runtime negatives
  reject omitted lifetime/call proof, a wrong actual formal high register, and
  an extra real PHA/PLA pair that preserves final CPU.
- Three actual production-pass primitive CFG families run **196,608 paired
  byte/status cases**, including decimal statuses and rotating SPs with wrap.
  This is backend equivalence, not a source-language decimal-domain claim or
  an independent arithmetic oracle. Source arithmetic grids remain D-clear.
- 23 independent static negatives reject malformed edits, outside entries,
  address taking, physical stack/mode effects and invalid nested logical owners.
- All 21 changed corpus fixtures have exact typed transformation/data-geometry
  certificates and independent complete golden-assertion replay. Every retained
  opcode frequency and erased call/return hit is accounted for, and exact host
  instruction/cycle/interception totals reproduce. This layer does not claim
  raw equality of relocated pointer representations or unused speculative fetches.
- An additional experimental corpus bisimulator remains incomplete and is
  excluded from accepted counts: private pointer bytes legitimately relocate,
  and page layout changes unused instruction-fetch callbacks. Its strict checks
  were not relaxed to make these cases pass. The accepted corpus layers above
  remain distinct from the stronger seven-domain source bisimulation.
- Focused VICE runs execute five independent integer-oracle cases each for the
  original static and stack nested workloads, including counts 0 and 255.
  All ten source cases/four plan steps pass with normal interrupts enabled.

Pinned Peddle omits a PLA dummy-read callback; no claim covers that missing
physical callback. Host timing excludes intercepted calls and C64 bus/ROM
contention. VICE is the separate real C64 integration check. R198's final
emission certificate binds its measured profile images to the final prior
compiler; R200 measures the exact installed binary, without a later Debug rebuild.

## Evidence and next work

[Machine-readable record](optimization/round200-late-closed-inline.json),
[all changed rows](optimization/round200-comparison.md),
[implementation patch](optimization/round200-implementation.patch), and the
R200 before/after JSONL snapshots preserve original/prior baselines. The frozen
record has 3,088 direct hashes and 92 source archives. Executed proof drivers,
logs and binaries remain under `build/opt-after/round200`; replay with
`python3 build/opt-after/round200/final-audit.py`.

Next inspect the new nested static output for repeated parameter setup and
owned copies, then implement the smallest profitable alias/data-coalescing or
carried-state increment. Carrying 4*i/salt needs exact reconstruction of existing
source values and a target cost model. Branch layout is also a measured target:
22,452 nominal cycle savings lost 2,338 cycles to placement in this round.
Keep both calling conventions, full widths, public roots and memory accounting.
