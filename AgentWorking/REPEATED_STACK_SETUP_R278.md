# R278 · Reusing private software-stack setup

The baseline is [R277](STATIC_CALL_SCHEDULING_R277.md), Git checkpoint
`940cb41`. Both compilers built the same sources using ordinary CLI compilation
and 64tass 1.60.3243. Both versions of each benchmark retain their real calls.

## Measured effects

Peddle timed the complete benchmark interval on 224 inputs per row. PRG
size includes the load address. Working storage is already in the PRG.

| Word workload | ABI | Cycles before | Cycles after | Reduction | PRG bytes | Working bytes | HW peak |
|---|---|---:|---:|---:|---:|---:|---:|
| Sum | Static | 3,384,736 | 3,384,736 | 0% | 318 | 21 | 9 |
| Sum | Stack | 4,967,872 | 4,733,440 | 4.72% | 436 → 404 | 13 | 9 |
| Expression | Static | 5,718,400 | 5,718,400 | 0% | 362 | 23 | 11 |
| Expression | Stack | 7,940,672 | 7,706,240 | 2.95% | 479 → 473 | 13 | 10 |

Each positive count saves 22 cycles per iteration. Each stack program
saved 234,432 cycles over its grid. All 16 zero-count cases per program
tied. Resident load size fell by 32 and 6 bytes respectively. Both stack
programs still reserve 256 bytes and touch six distinct zero-page bytes
over the lifecycle. Stack writes reach 14 and 16 bytes respectively.
Static programs touch two zero-page bytes and reserve no software stack.
Hardware peaks exclude the outer harness call. No additional RAM is needed.

Across the eight paired workloads, 416 of 14,708 comparisons improved,
14,292 tied and none slowed. Branch, leaf, nested, affine sums, mixed
comparisons and division stayed byte-identical for both ABIs. The other
41 surveyed images include both games and the spreadsheet and also stayed
exact. These results measure the change from R277. They establish no
speedup for those applications or comparison with another compiler.

## Design

Oscar64's [cross-block bypass](https://github.com/drmortalwombat/oscar64/blob/1a4bd50982a344c7726cd77745258796c3dd5cbb/oscar64/NativeCodeGenerator.cpp#L23771)
and [paired zero-page stores](https://github.com/drmortalwombat/oscar64/blob/1a4bd50982a344c7726cd77745258796c3dd5cbb/oscar64/NativeCodeGenerator.cpp#L26987)
use native data flow and liveness to decide which memory operations can
be combined or bypassed. ZeroPage applies that principle to the physical
stack state left by a previous call. See the [broader compiler study](OSCAR64_OPTIMIZER_ARCHITECTURE_2026-12-11.md).

* Record the prior and incoming byte at the exact physical cell used by
  the stack interpreter. Every represented execution must establish equality.
  The consumer separately proves privacy, source ownership and call identity.
* Match the link to the caller's frame extent, even when the current FP
  already points to a child. Require exact full child FP and SP at the guard
  and the outgoing JSR. The callee can have different frame addresses on
  other edges. Both word tests exercise the same leaf at $c800 and $c80a.
* Remove the four stores and four immediate producers as a unit. Hide all
  proposed deletions from the liveness query. Require dead A/N/Z on each
  path to the call and through the callee entry. Keep every parameter byte,
  guard, overflow trap, call and return. Rebuild the graph and recheck every
  retained access and FP/SP bound after editing. Unknown aliasing, ambiguous
  control, observed storage, unsupported layout or public interfaces decline.
* The eight instructions cost 18 bytes. Sum also releases 14 bytes of prior
  padding. Expression needs 26 bytes of total fill to avoid a slower exit.
  The branch at $08fe takes its page from $0900 and targets $0961. Search
  from zero fill, check signed displacements and every formerly same-page
  branch, then verify every retained PC. The final PRGs match the compact
  sum and aligned expression [R277 probes](optimization/round277-stack-probes.json)
  byte for byte. Shifted-layout tests exercise five other starting positions.

## Checks and history

* [Per-case cycles, footprint and image hashes](optimization/round278-stack-setup.json)
  include both compilers. The 362-input host corpus including 356 timed
  fixtures and 853 module sidecars stayed exact. Relative to the 319 matching
  R137 sources the development compiler remains 6,933 bytes and 130,532
  cycles smaller in aggregate. The earlier R274 allocation qualification
  remains separate.
* [Independent native comparison](optimization/round278-stack-setup-native.json)
  covers 139,968 stack pairs, including all 65,536 seeds at count one for
  each workload, every byte count on 16 seeds and extra status/SP trials.
  139,904 improved and 64 tied. The native runner saw 5,468,480 calls and
  20,614,208 parameter bytes per side. It checked frame contents, restored
  pointers, hardware return payloads, returns, ports and outputs. It also
  repeated 147,834 static controls. Five corrupted binaries were rejected
  in each mode. These grids overlap the timed grids. [Reproduction](../docs/testing.md#repeated-stack-setup).
* ReleaseSafe passed 1,733 root and 15 runner tests. The host runner passed
  247 language cases, 571 expected compile errors, 9 expected runtime failures
  and 109 smoke cases. All 30 script tests, five optimization report steps,
  96 demos, 74 section checks and both spreadsheet disk builds passed.
  All 552 production image checks matched the saved set. The installed
  compiler reproduced all 45 survey PRGs, assembly, labels and normalized
  maps. [VICE](optimization/round278-stack-setup-vice.json) passed 16 plans,
  144 cases and 32 steps with normal interrupts. The launcher redirects BASIC
  SYS to a test driver while preserving all compiled native code and data.

## Application experiments for the next round

These [reassembled experiments](optimization/round278-application-probes.json)
are outside the shipped pass. Start at main and stop at the first keyboard
wait. Compare 1,000 screen bytes, 1,000 color bytes, game state, game
pointer relative to its symbol, and A/X/Y/P/SP across 32 status/SP trials.
The trial arrays give status, old cycles, new cycles and shared state digest.

| Assembly experiment | Original game | Idiomatic game |
|---|---:|---:|
| Baseline cycles | 25,515 | 25,420 |
| Omit 78 repeated startup loads/transfers | 25,359 | 25,340 |
| PRG bytes for startup experiment | 7,518 → 7,382 | 7,677 → 7,546 |
| Schedule seven formal stores directly in the board loop, fixed extent | 25,290 | 25,195 |

The idiomatic program picked up five bytes in the clear-screen alignment
guard after shrinking main. A separate placement sweep used actual moved
entry labels and bypassed BASIC SYS. It demonstrates how sensitive the
result is to placement. The board-loop experiment retained scratch writes
and skipped 18 bytes of fill with a JMP to each original JSR. It saves
25 cycles per cell, or 225 per redraw, at unchanged image size. Before
enabling this, prove non-aliasing across the remaining argument reads,
including the idiomatic game's indirect board read. Repeat the full
gameplay and renderer checks before counting any application gains.
