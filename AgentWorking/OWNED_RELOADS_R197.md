# Round197: stable owned reloads after inlining and aliasing

A late value pass revisits real loads after private parameter aliases and
inlining have exposed byte identity. It removes an owned direct load only when
its destination already holds the same byte and simultaneous source-aware
liveness proves the removed NZ refresh unobserved. The first value producer,
source publications, stores and all volatile/MMIO reads remain. No signature,
calling convention, frame width, memory artifact or language syntax changes.

| Same-source profile | PRG bytes | Aggregate Peddle cycles | Fewer cycles |
|---|---:|---:|---:|
| Original nested static | 296→293 | 1,973,077→1,930,261 | 2.170% |
| Retained static XOR | 285→282 | 1,536,321→1,492,677 | 2.841% |
| Addition static | 281→278 | 1,285,225→1,242,345 | 3.336% |
| Masked static | 280→277 | 1,242,345→1,199,465 | 3.452% |

Each saves3B and4cy per executed reload. The original thirteen other profiles,
two other retained profiles and masked stack are byte-identical; all20 remain
in the matrix, including every stack counterpart. Default-static nested is a
separate source/calling profile and remains293B/2,392,237cy. Do not substitute its
result for the original nested static result.

Working RAM, ZP use, hardware-stack peaks and software-stack high-water/capacity
stay equal. Masked static/stack retain26/24B working RAM and6/8B hardware peaks;
masked stack retains4B written inside256B reserved. Smaller PRGs save resident
code bytes without reclaiming working data or reserved stack space.

Two of345 corpus programs each save3B/4cy: parity/unions/tagged_unions and
parity/unit_lowering/optimization_direct_operands, under tests/fixtures/emu/lang/pass/.
The6B/8cy total is entirely instruction work; branch/index page deltas are zero.
No measured image grows. Common321 exact-input R137–197 totals:-5,807B/-76,811cy.

The pass reuses byte value numbers with actual overlapping-write invalidation.
Owned frames must be visible RAM. Unknown/numeric/indexed/indirect memory,
physical stack operations, calls, labels and source boundaries clear the
relevant facts conservatively. The new mode does not introduce transfers or
literal substitutions, and does not enroll promoted ZP cells. Effective
first-class function frame policies govern the private arena proof. Public,
module, placement and image/hardware observer gates remain. Every tentative
reload is closed before querying NZ so disappearing flag kills cannot certify
one another.

The independent proof uses actual assembled addresses rather than production
value IDs. Each omitted owned reload has an old physical instruction PC and a
new anchor reading the actual A, X or Y. That register must equal real owned
memory; for an existing logical parameter alias it must also equal the full
source cell's published byte. The logical read event remains in its original
ordered stream. No value is fetched from a shadow to supply CPU state. Full
formal high-byte snapshots remain exact even when only the low byte is used.
All raw A/X/Y/P/SP at calls/returns/final state and actual hardware bytes/events
stay checked. Only preexisting real JSR return-byte identity normalization is
used; private Y and hardware-cell lifetime relaxations are unnecessary here.

Verification passed:

- 1,370 Zig tests,14 report tests and187 targeted tests.
- Full host suite:230 language passes,571 expected compile failures,nine
  expected runtime failures,109 smoke cases;74 section-marker fixtures.
- Seven freshly executed source domains:487,424 pairs, comprising278,528
  changed and208,896 unchanged. Each covers every word seed/count1 plus16 edge
  seeds/all byte counts, with four rotating SP contexts. Original nested static
  joins the six retained/masked domains.2,351,104 actual register-read checks
  execute across the four changed domains with independent integer oracles.
- Eleven primitive families,720,896 all-byte/status pairs with four rotating SP
  contexts, including wrap (not a full SP Cartesian product). Actual production
  assembly covers A/X/Y loads, store forwarding, transfers, word high bytes,
  carry preservation, a three-load simultaneous case and a retained read-to-clear
  device read. Every certified old read and actual new register check must hit;
  all remaining exposed physical read/write events, full hardware page and both
  owned data bytes agree. Raw CPU has a separate integer/flag oracle.
- Sixteen independent static negatives/five positive controls. Six runtime
  negatives reject missing/wrong register anchors, missing retained physical
  reads, corrupt complete high snapshots, a wrong primitive register and an
  omitted MMIO read despite equal final CPU.
- Sixty benchmark and two complete changed-corpus paired instruction traces.
- Four VICE steps across matched masked static and stack sources, with normal
  interrupts and independent integer results.
- 103 module/placement PRGs and818 module/disk sidecars remain identical.

Pinned Peddle's PLA dummy-read callback omission remains outside physical-bus
coverage claims; vendored emulator code is unchanged. Source arithmetic domains
start D-clear; load/store/transfer/CMP primitive domains cover every status
input. Host compilation latency was not measured. No competitor ranking claim.

The exact R196 baseline compiler is
`8ba54e4f54414e81b195621ab5ce8ec8683c7d58b8622f27a623af7ead6732ae`.
The measured and installed R197 compiler is
`ea3386c6f7827e4f2c87c67c8670aede73cf7fed42fc45cdcba957fe6741b8b9`.
Evidence: [record](optimization/round197-owned-reloads.json),
[comparison](optimization/round197-comparison.md),
[implementation](optimization/round197-implementation.patch).

Pinned reference lessons: Oscar64 NativeCodeGenerator's unused-result removal
and Prog8 AsmOptimizer's stable nonvolatile index-reload checks, inspected from
build/optimization-research/. Their guards guide the design; these measurements
compare saved ZeroPage compiler versions, not competitor rankings. A separate
pure-result probe found47 candidate-containing programs/177 instructions before
public/image/ASM gates; it is diagnostic, not an accepted saving or proof.
