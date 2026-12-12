# R201: bounded cleanup after late inlining

Installed compiler: `2406a7d7a7c0d4f5bae7dae61cf862d1c371a86494b87fde0ddc6db60e9c74be`.
Exact R200 baseline: `9436dbae1160c933969eafd3314e5bc9ceee6022bcf5722f43f849f82c2e2789`.
The first-class memory and calling-convention examples remain unchanged.

After a successful late inline, run the existing dead-CPU pass once, then the
existing stable owned-reload pass once. In nested static, deleting a dead `TXA`
lets A retain the argument byte, making the moved body's following LDA redundant.
No new transformation algorithm or optimization flag is added. The sequence is
bounded and runs only when late inlining actually changed the image. Probes of
all 20 calling profiles and all 21 R200 late-changed corpus inputs show identical
assembly after that pair versus another dead/known/reload/dead sweep.

## Measurements against R200

| Original calling profile | PRG bytes | Aggregate CPU cycles | Lifecycle hardware peak |
| --- | ---: | ---: | ---: |
| Static branch | 310 → 310 | 1,338,769 → 1,338,769 | 6 → 6 B |
| Static leaf | 226 → 226 | 952,825 → 952,825 | 2 → 2 B |
| Static nested | **289 → 285** | **1,801,813 → 1,737,589** | 4 → 4 B |
| Stack branch | 342 → 342 | 1,551,624 → 1,551,624 | 6 → 6 B |
| Stack leaf | 277 → 277 | 1,465,215 → 1,465,215 | 6 → 6 B |
| Stack nested | 389 → 389 | 3,113,551 → 3,113,551 | 8 → 8 B |

Nested static saves another **64,224 cycles / 3.564%** and four bytes. Each loop
iteration saves exactly six cycles; zero iterations save zero. Across R200 and
R201 together, nested static goes from 293 B/1,930,261 cycles to 285 B/1,737,589:
about **9.982% fewer cycles**. These percentages describe this protocol workload,
not an overall compiler speedup.

All other 19 calling profiles retain exact PRG/assembly/labels. All 4,628 current
protocol executions pass. Static working RAM stays 26/19/25 B for branch/leaf/
nested; stack working RAM stays 24/19/19 B. Static lifecycle ZP remains two bytes,
stack six; stack arena reservations remain 256 B with written high-water marks
3/4/17 B. Every calling profile's hardware peak, complete static/data allocation,
zero-page claim and software-stack metric is unchanged this round.

Across the same 345 corpus inputs, nine programs save **19 PRG bytes and 374
cycles net**. Exact tracing attributes 340 cycles to deleted instructions and
34 more to fewer branch-page crossings; indexed-page delta is zero. No program
grows or slows. The switch-result fixture saves one byte but no net cycles:
its two deleted cycles are offset by two extra branch-page cycles. All previous
R200 tic-tac-toe regressions remain part of that baseline and are not concealed.
The saved 103 module/placement PRGs and 818 module/disk sidecars remain identical.

The common 321 unchanged-input programs since R137 now total **6,014 fewer PRG
bytes and 98,118 fewer measured cycles**. Fixtures have different execution
budgets, so this sum is not a universal speedup percentage.

## Proof and ABI boundaries

The two production algorithms retain their original source/observer, allocation,
full physical-flag, and public/module/DLL/placement guards. Their source files
are byte-identical to the frozen R197/R198 implementations. Existing all-status
primitive evidence is retained explicitly; **zero fresh backend primitive pairs**
are claimed for this composition increment.

Independent proofs bind two actual stages: pure deletion against the real
intermediate assembly, then owned-byte/NZ equality against the final assembly.
Intermediate section facts come from actual assembler boundary anchors, separately
identified from compiler-produced maps. Every source token and every uncertified
instruction remains. Source types, labels, widths, initial data and memory claims
are independently bound to actual sources and compiler/assembler outputs.

At every physical call, return and root, raw A/X/Y/P/SP remain exact. Every
hardware-stack event and byte remains checked, with ordinary return-address
identities bound to actual calls. No hardware lifetime or ABI register mask is
introduced. At synthetic inline markers, ordered complete typed source words
remain exact. These comments do not make an otherwise dead scratch CPU result
observable. R200's extra raw logical-entry check certified its call deletion with
an identical body; R201 additionally proves each removed intermediate CPU result
has no physical or source consumer before a real overwrite. Actual source byte
publications and unread formal highs remain checked; shadows never supply CPU
state.

This required merging logical boundary snapshots with source publications in
raw-line order. After removing a reload, an inline entry and later publications
can share a PC. Capturing every publication before the boundary would falsely
move a later value back to entry. The checker now preserves their actual order.
Retained typed absolute RMW reads of induction cells are explicitly checked;
no RMW instruction can be removed or replaced by a register-read certificate.

## Verification

- 1,385 Zig tests, 14 report tests and 197 targeted tests pass.
- Full host suite: 230 language pass, 571 compile-fail, nine runtime-fail,
  109 smoke cases. Section stripping retains exact bytes for 74 fixtures.
- **139,264 fresh source pairs**: original nested static and the actual affine
  unit source each run every word seed at count one plus 16 edge seeds at all
  256 byte counts, with four rotating SP contexts and D-clear arithmetic.
  Independent integer oracles check both recurrences.
- Nested proof checks 8,228,864 actual source-byte publications and 587,776
  actual replacement-register reads against real RAM and source values. Across
  both domains, 75,702,272 source boundary **byte** checks preserve complete
  words. Raw physical/root CPU, source role streams, all hardware events and
  mapped ordinary RAM remain exact. Direct proof hardware peaks exclude the
  outer caller; lifecycle measurements remain separate.
- Ten independent static negatives reject live A/NZ, unknown source observers,
  real calls/stores, overlapping writes and different actual register values.
  Five runtime negatives reject a missing/wrong actual read point, an omitted
  logical word snapshot, a wrong actual unread formal high and real PHA/PLA
  operations that preserve final CPU but add hardware events.
- All nine changed corpus fixtures have independent staged certificates and
  complete golden-assertion/opcode/cycle replay. These corpus layers do not
  assert raw private pointer-bit or unused speculative fetch equality.
- Focused VICE executes five independent source oracle cases each for original
  static and stack nested workloads, including count zero and 255. All ten
  cases/four plan steps pass with normal interrupts enabled.

One affine assembly expectation was updated: Y=1 at the former callee exit is
now dead because the inlined caller overwrites Y before reading it. The actual
unit source is separately compiled and checked over 69,632 oracle cases, retaining
zero-trip/exit flags and full physical/root state. Its PRG shrinks 176 → 173 B,
with two to four cycles saved per invocation. The initial failed expectation is
retained in the history; it was not treated as a passing gate.

Pinned Peddle still omits a PLA dummy-read callback. Host timing excludes
intercepted calls and C64 bus/ROM contention; VICE is the separate C64 gate.
Both physical calling conventions stay in the matrix. No first-class source
artifact, public interface, source width, register return contract or CLI setting
changes. No later compiler rebuild intervenes between measurements and installation.

## History and next work

[Full record](optimization/round201-post-inline-cleanup.json),
[changed corpus rows](optimization/round201-comparison.md),
[patch](optimization/round201-implementation.patch), and before/after JSONL
snapshots retain R200 and original baselines. The record freezes 3,104 direct
hashes and 93 source archives. Executed drivers, logs and binaries are under
`build/opt-after/round201`; replay:
`python3 build/opt-after/round201/final-audit.py`.

Next investigate readonly parameter coalescing for branching/nested inline
helpers. Nested still copies caller state and induction words into private
formal storage. The existing alias gate admits only source arithmetic leaves
with const bindings, so it rejects workload_update's mutable local and nested
call even after those calls have disappeared physically. Any extension needs
source purity/readonly evidence, closed CFG lifetime and logical-context proof,
complete formal snapshots, all overlapping-write/escape checks and a target
cost calculation. Measure an unshipped probe first; do not broaden the source
purity gate merely to make this one example fit. Carried 4*i/salt state and branch
layout remain further measured targets. The overall optimization goal stays active.
