# R177: bounded word shifts preserve live flags

R177 is enabled and verified. A local zero-X definition plus low A below 128
lets the compiler replace the general word shift with `ASL/TAY`, or with
`ASL/PHA/PLA` for the hardware-stack form. X remains zero, C becomes zero in
both generations, and final N/Z come from the identical low byte. V/D/I and SP
also agree. Unlike the R174/R175 specialization, this works with live flags.
It retains every physical stack operation and value.

Bounds come from immediate LDA, AND, accumulator LSR and TXA with known zero X.
The actual widened-mask emitter uses a kept `PHA/TXA/AND #0/TAX/PLA` sequence.
R177 recognizes that complete sequence to preserve the low bound across PLA
and recover zero X. It requires the preceding zero-X fact in this first slice.
No interior source event, label or unknown operation may enter the sequence.
New facts from that bridge enroll only label-free bounded shifts and do not
consume old general-packet scratch serials. The pass retains its conservative
post-shift invalidation rather than assuming zero X for a subsequent packet.

The new `bounded_shift_static.zp64` and `bounded_shift_stack.zp64` examples
scale a runtime byte after masking to 127. They supplement the previous public
examples and all fourteen original profiles. The stack example passes its
argument through a real private software-stack bridge to the same exported
static kernel. Direct shifts in stack functions and exported stack functions
remain unsupported; no source feature or calling convention changed.

| New masked-scale scope | PRG bytes | Mean cycles | Cycle improvement | Working RAM | HW peak | Live software allocation |
| --- | --- | --- | --- | --- | --- | --- |
| Public static helper | 123 → 120 | 50 → 44 | 12.00% | 9B | 1B | 0B |
| Public entry through stack bridge | 318 → 315 | 291 → 285 | 2.06% | 12B | 5B | 3B |
| Static whole main | 123 → 120 | 169 → 163 | 3.55% | 9B | 5B | 0B |
| Stack-bridge whole main | 318 → 315 | 426 → 420 | 1.41% | 12B | 9B | 3B |

Each invocation saves six cycles. Public entries cover 65,536 seed/context
cases each; whole-main rows cover 69,632 and include real source initialization
and output writes. The stack example reserves 256B; prefix 253 exactly fills it
and improves 297 → 291 cycles. Prefix 254 traps before the kernel, with unchanged
timing. All resident allocations, hardware/software peaks and ZP remain unchanged.

The earlier public examples remain 121/316B and 45.5/286.5 public-entry cycles.
All fourteen original static/stack/default/expression images and timings also
match R176. Seven of 344 historical corpus cases save 45B and 76 cycles total,
without regressions. They include all three Oscar64 odd-constant-multiply
fixtures (nine bytes/eighteen cycles each), word-store streaming and REU materialize
controls. The original 321-image R137–177 aggregate is 4,769B smaller and 64,317
cycles faster. Those totals sum separate fixture runs, not one application's
speedup. All 103 module/placement PRGs and 818 module/disk artifacts agree.

Independent Python analysis proves the reaching X and A bounds and every exact
instruction deletion. It permits removal only of obsolete optimizer-owned
branch labels; source labels, stores, data geometry and source assignment events
remain. The source matrix retains typed parameters/locals/returns, precise
saved-FP links, arbitrary caller prefixes, raw call states and ordinary RAM.
Every hardware byte and ordered access is checked, normalizing only validated
actual JSR return bytes; every other overwrite clears identity. Negative tests
reject nine corrupted bound/packet proofs, bad source assignments, missing link
ownership and extra PHP/PLP even with equal final result/raw ABI.

Verification passes 1,231 Zig tests (13 new), 14 report tests, full host
(229 language pass, 571 compile-fail, nine runtime-fail, 109 smoke), 74 section
fixtures and a focused two-step VICE run. Fresh Peddle evidence is 8,388,608
primitive pairs plus 532,480 new source pairs: **8,921,088** total. The raw matrix
checks every incoming AX word, four status contexts including 4,194,304 D-set
cases, two Y edges, four SP contexts and two code bases. Both packet kinds,
AND/LSR, the real mask bridge and unknown-high/high-mask fallback are covered.
General live-flag Y/hardware packets save eight/six cycles. Already specialized
dead-flag carry packets save three; the corpus uses both paths.

Another 6,930,432 unchanged source oracle domains transfer old SHA-checked
evidence (6,397,952 historical domains plus 532,480 earlier public domains).
They are not fresh executions. Additional main/boundary/timing probes stay
separate. Host Debug compilation samples and dispersion remain in the record;
they are indicative local measurements, not target speed or a host speed claim.

Compiler SHA:
`9e5a4c5b733d5a75a68baaf371ab3397819a1494f60bf8bc12b918a89994f69b`.
The [frozen record](optimization/round177-bounded-shifts.json) includes before/
after corpus, implementation patch, source/ABI and raw proofs, memory costs and
verifier sources. Its generator replays byte-identically. No competitor was rebuilt.

Next: the retained mask bridge itself still spends `TXA/AND #0/TAX` clearing an
already-zero X. A later pass can remove just those three instructions (4B/6cy)
while retaining PHA/PLA and exact flags. Enroll after bounded-shift analysis so
existing low-A information is preserved. Also extend bound recovery through
the exact high-clearing bridge when incoming X is unknown: AND #0 independently
proves the restored high byte zero. Keep that analysis improvement distinct from
deleting high-byte arithmetic, which requires known incoming zero X.
