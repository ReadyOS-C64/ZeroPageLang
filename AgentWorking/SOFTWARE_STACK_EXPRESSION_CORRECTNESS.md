# Preserve stack expression widths and pending operands

Round 144 repairs the defects found during R143's mixed-argument exploration.
A u8 frame slot widened to a word loads just that byte and establishes X=0;
it never reads the adjacent slot. Narrow cast results and byte-returning calls
also zero-extend when used as words. Widening preserves low-result N/Z for
return forwarding. Signed widening and signed/unsigned conversions remain
explicitly rejected; this adds no cast syntax or signed arithmetic feature.

Recursive arithmetic and comparisons no longer publish a pending RHS into
shared math scratch before evaluating a scratch-using LHS. Nontrivial operands
evaluate left first, with the left value held on the hardware stack until the
RHS is ready. Byte saves use PHA/PLA; words save and restore A/X. Pure leaf
loads with call-free right operands retain the original short path. Calls on
the right also require capturing the left before its effects. This aligns
stack expressions with static expression evaluation and protects recursive
scratch ownership. Existing direct-operand selection remains in place.

Software-frame layouts and scratch allocations are unchanged. A protected
byte operation adds two code bytes/seven cycles and one transient hardware
stack byte. A protected word operation adds six bytes/18 cycles and two
transient hardware stack bytes. Recursive or nested calls can increase the
combined peak. Correctly clearing a narrow cast/call result adds four code
bytes; direct u8-slot widening instead removes three bytes of invalid word
load code. These costs are reported against the old behavior, including its
wrong results; they are not claimed as performance wins.

All 328 paired programs retain identical PRGs, measured timing/instructions,
intercepted calls, hardware stack peaks, written stack high-water marks,
reservations and static storage. Retained labels, non-code section sizes,
103 module/placement controls and 818 DLL sidecars/disk payloads also match.
The six ABI benchmarks remain:

| Workload | Static bytes / cycles | Stack bytes / cycles | Stack live / written / reserved B | Hardware peak static / stack B |
| --- | ---: | ---: | ---: | ---: |
| Branching | 170 / 9,412 | 199 / 11,406 | 4 / 4 / 256 | 5 / 4 |
| Leaf | 168 / 10,045 | 203 / 14,029 | 7 / 7 / 256 | 3 / 4 |
| Nested | 290 / 16,046 | 505 / 35,693 | 20 / 20 / 256 | 5 / 6 |

The 19/20/22-byte nested boundary programs also match R143 exactly, including
the overflow trap and successful results. R137–144 still save 1,666 PRG bytes
and 14,698 Peddle cycles across the same 321 original programs. Nine added
fixtures are excluded from that cumulative comparison.
[Paired comparison](optimization/round144-comparison.md),
[cumulative comparison](optimization/rounds137-144-comparison.md).

Two new positive regression programs cover the previously untested behavior.
Their old/new PRGs are 1,774 → 1,805 bytes for the expression matrix and
450 → 456 for call order. They are excluded from paired performance deltas
because the old compiler fails their assertions. The call-order probe returns
the same word but previously performed its writes in reverse order. Capturing
the word adds 18 cycles and raises its helper's hardware stack peak 2 → 4;
the static counterpart stays at four bytes and 187 cycles. Software pointer
state and surrounding RAM canaries match.

Verification passes:

- 1,043 Zig tests and 14 report tests; 74 assembler section round trips.
- Full host suite: 215 language-pass, 568 compile-fail, nine runtime-fail and
  109 smoke cases, all using the final compiler pin.
- 590,848 independently checked expression cases, including every byte pair
  for adjacent slots, every word input for nested arithmetic, both association
  shapes, byte/word calls, narrow casts, locals and nested comparisons. The
  old compiler produces 328,189 wrong results in this matrix; the new compiler
  produces none. Right-associated word arithmetic and call-result controls
  retain correct results in both versions.
- 16,384 one-byte-frame boundary cases across four bases, two ZP pair choices
  and standalone/module contexts. The $CFFF case keeps the next byte at
  $D000 out of the load. Module names, ordinals, frame size, parameter offsets
  and return types match. Low-result N/Z, pointers, stack balance and canaries
  pass for every input.
- 32 effect-order cases with dynamic FP offsets and initial registers check
  the value, observable write order, pointer restoration and hardware peaks.
- The exact R143 reproducer now returns all three expected results.
- Two fresh VICE runs verify the expression matrix and an exact one-byte
  frame ending at $D000. Both manifests have distinct run directories and
  match their source plans. No existing standard demo changes binary.

Peddle timing excludes intercepted test/KERNAL calls and VIC/CIA/ROM timing.
[Hash-bound verification and per-function costs](optimization/round144-expression-correctness.json),
[expression replay](optimization/round144-native-expressions.json),
[width boundaries](optimization/round144-native-width-boundaries.json),
[call order](optimization/round144-native-call-order.json).

The next optimizer pass can extend entry-state facts to known FP offsets and
specialize loads/stores in closed stack callees. Preserve unknown joins,
recursive growth, public/module entry points and observer barriers.
[Next design](SOFTWARE_STACK_KNOWN_FRAME_PLAN.md).
