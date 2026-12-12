# R178: zero high-byte mask arithmetic and word-input bounds

R178 is enabled and verified. A late pass recognizes the complete compiler
`PHA/TXA/AND #0/TAX/PLA` mask sequence. When incoming X is locally proved zero,
it removes only TXA/AND0/TAX, saving four bytes and six cycles. PHA/PLA remain,
with identical values, stack addresses and SP effects. PLA restores the same
N/Z, and A/X/Y/C/V/D/I agree even when live. Calls, mode/control barriers,
unknown X writes, interior labels/events, image/stack observers and module/fixed
placements retain fallback. No public interface, source feature or ABI changed.

Separately, a retained mask sequence proves output X zero even if its input
high byte was unknown. Bound recovery now uses that fact and the restored low-A
bound. It never treats output zero as permission to remove a necessary clear.
New facts remain restricted to label-free bounded shifts, preserving old
general scratch serials. The late cleanup runs after bounded shifts so those
earlier proofs still see the intact mask sequence.

Two new `word_bounded_shift_static.zp64` / `word_bounded_shift_stack.zp64`
examples add real u16 arguments. All 65,536 input words are source-reachable;
masking and scaling are ordinary language expressions. Together with the
previous byte examples, they distinguish known-zero high bytes from unknown
word inputs. The stack parameter path uses a real private stack bridge to the
same exported static arithmetic kernel. Direct stack shifts and exported stack
functions remain outside the supported subset.

| Public-entry scope | PRG bytes | Mean cycles | Cycle improvement | Working RAM | HW peak | Live software allocation |
| --- | --- | --- | --- | --- | --- | --- |
| Masked byte static helper | 120 → 116 | 44 → 38 | 13.64% | 9B | 1B | 0B |
| Masked byte stack bridge | 315 → 311 | 285 → 279 | 2.11% | 12B | 5B | 3B |
| Masked word static helper | 135 → 132 | 52 → 46 | 11.54% | 10B | 1B | 0B |
| Masked word stack bridge | 346 → 343 | 320 → 314 | 1.88% | 14B | 5B | 4B |

Every invocation saves six cycles. Before and after use identical source per
row; byte and word rows are different source profiles, not interchangeable
baselines. Wider parameters explain the word examples' additional resident
storage and one extra live software byte, not an optimizer memory regression.
Each stack example reserves 256B; all paired allocations and stack/ZP footprints
remain unchanged. Byte prefix 253 and word prefix 252 fit exactly. The next
prefix traps before entering the kernel, with unchanged overflow timing.

Whole-main rows separately include actual source initialization, calls and
output writes. Byte static/stack means improve 163 → 157 / 420 → 414 cycles;
word static/stack improve 193 → 187 / 477 → 471. Hardware peaks stay 5B/9B.
Direct public entries cover 65,536 cases each and whole-main rows 69,632.
The earlier unmasked public sources remain 121/316B and 45.5/286.5 entry cycles.

All fourteen original benchmark profiles and all 344 historical corpus images
and timings match R177. There is no new original-benchmark or corpus gain in
this round. The original 321-image R137–178 aggregate remains 4,769B smaller
and 64,317 cycles faster; those totals sum separate fixture runs. All 103
module/placement PRGs and 818 module/disk artifacts remain identical.

Independent Python analysis proves every deletion, incoming-zero requirement
and the distinct output-zero inference. Full typed source/call/return/frame/
saved-FP ownership proofs remain. Ordinary RAM, all 256 hardware bytes and every
ordered stack access agree; only validated actual JSR return bytes normalize
to their call identity, and every non-JSR overwrite clears that identity.
Corrupted bounds, bad source assignments, missing frame-link ownership and
extra PHP/PLP preserving the result/raw ABI are rejected. No inactive-stack or
arena mask was added.

Verification passes 1,237 Zig tests (six new), 14 report tests, full host
(229 language pass, 571 compile-fail, nine runtime-fail, 109 smoke), 74 section
fixtures and focused two-step VICE on the word stack example. Fresh Peddle
evidence is 8,388,608 primitive pairs plus 1,064,960 source pairs:
**9,453,568** total. The raw matrix covers every incoming AX word, four status
contexts including 4,194,304 D-set cases, two Y edges, four SP contexts and two
code bases. Known, unknown and nonzero high bytes, repeated masks and both shift
forms are included. Another 6,930,432 unchanged source domains transfer old
SHA-checked evidence; they are not fresh executions. Main/boundary/timing and
the twelve new instruction profiles are separately counted.

Compiler SHA:
`b2c2e7a5a0cc418a90bd47c3eabaea2ba7caaedbaa4f0123cc33c379ba7af7d2`.
The [frozen record](optimization/round178-zero-high-masks.json) contains the
patch, paired size/performance/memory data and verifier sources; its generator
replays byte-identically. [Complete source copies](optimization/round178-source-content.json)
archive all twenty benchmark inputs against their actual compile/proof hashes.
Host Debug compilation samples remain in the record, not a target speed claim.
No competitor was rebuilt.

To return to gains on the original benchmarks, the new
[instruction profiles](optimization/round178-hotspots.json) attribute every
cycle at canonical and highest-count inputs for all six originals. Their
outputs and cycle totals match the independent protocol and saved measurements;
per-instruction test labels reassemble byte-identically. Static leaf already
inlines `workload_step`, but still writes its input parameter's two static bytes
without any remaining loads of those bytes. Those two stores cost eight cycles
per loop iteration. Static nested has related inlined argument traffic. Next
audit closed private, fully inlined parameter cells for late store pruning,
retaining typed logical argument values and protecting every public/addressable
interface. Then examine private callee entry reloads already satisfied by all
actual callers. Do not introduce fixed-input assumptions or equate a hot-site
opportunity with a measured improvement.

Further arithmetic opportunities remain: a retained unknown-high AND0 clear can
be strength-reduced to LDX #0 while retaining PHA/PLA, and a known-zero high
byte makes other immediate AND masks redundant too. Keep these separate from
the next original-benchmark work rather than presenting supplementary gains
as whole-compiler progress.
