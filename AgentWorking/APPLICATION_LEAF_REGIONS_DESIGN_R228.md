# R228: consume existing optimizer proofs in complete applications

The user priorities are broader loop/recurrence transformations, less software-stack overhead, and safe application coverage, ranked by benefit for implementation and proof effort. This round takes the application coverage item and reuses existing transformations. No language, flags, calling conventions, source types, arena policies or public interfaces change. Original application and benchmark sources are unchanged.

Normal compiler: `659d9b27509820cccfab03140a05c61d52644ba2cf494aa04ae7282a8bc8956e`. Prior installed R227: `169eeaf613710ed9811edc5465a15c277c946761860b7bd263daf51779a979ef`. The frozen record, implementation patch and installation report are under `AgentWorking/optimization/round228-*` and `build/opt-after/round228/`.

## Consumer and admission

The existing all-predecessor RAM reload pass proves that a register already equals an ordinary RAM byte on every reaching path, then proves the removed load's N/Z output dies before any consumer. Earlier deletions cannot establish later facts; cyclic availability and call/unknown/alias barriers retain their existing declines. RTS retains raw register/status consumers. The existing word high-load packet is a fallback when the RAM pass finds nothing: defer the high-byte read to the old TXA while retaining the PHA/PLA bridge and its payload. Neither proof's original whole-image admission was relaxed.

A new caller supplies a narrowly admitted complete private leaf region, whole-image storage identities, all-context source access bounds, and native address intervals. It accepts only default static closed applications without module/DLL exports, placements, explicit ZP/ABI configuration, other public roots or software-stack policies. Each selected function has unique labels, known internal control, no JSR/BRK/RTI/inline assembly, no external interior entry or code-address references, and its owned frame stays in ordinary RAM below $8000.

The whole retained source may contain assembly consisting solely of own scalar-byte LDA and fixed STA to border $D020 or color $D800–$DBFF. Its emitted preservation prologue and every actual instruction/write remain. Unknown assembly/control/banking/IRQ/code/HW/register observers decline. Literal origins below $0400, unsupported MMIO, unknown/computed pointer origins, pointer casts, heap/materialization effects, ambiguous bindings and unknown index/element widths decline. Pure original-AST ranges supply conservative unsigned bounds; mutable/escaped names retain their full type range. A maximum is applied to every literal origin, with full pointee width, wrap checks and a preceding dummy-read page. It is deliberately conservative, not selected-edge optimism.

Literal pointers alone are insufficient. Native immediate address origins and indexed data objects are resolved to their complete containing frames, extended by the source index enclosure (624×2 bytes in these applications) and a preceding 255-byte dummy-read margin. EVERY origin must be disjoint from EACH changed code interval, including all forwarded Game/Board addresses. Unknown origins decline. This protects code from even out-of-range accesses to application-owned objects. Encoded monotonic intervals include all code/data and the two known masked runtime padding grammars. Unknown directives, overlays or architectures decline. Actual 64tass addresses, complete frames/offsets and original source ASTs independently bind these enclosures in the QA certificates.

The pass fills saved bytes after the original final RTS/code section. Every following code/data address, source frame, function entry, real caller JSR address and return slot stays fixed. Internal labels remain named and may move; internal branches only shorten. Existing source counter sequences remain unchanged. No callsite inside a leaf moves because the selected leaf contains no JSR. This captures speed while preserving total image size and avoiding unproved layout changes. It does not establish generic all-application admission for other passes.

## Measured impact

| Unchanged source | Before | After | Effect |
|---|---:|---:|---|
| Complete idiomatic Tic image | 7,677 B | 7,677 B | 16 loads / 48 live instruction bytes become 48 unreachable padding bytes |
| Its drawBoard, 4,608 matched cases | 197,529,301 cy | 187,030,001 cy | −10,499,300 cy, 5.315% fewer; each case −1,976 to −2,304 cy; no regression |
| Its full main through first GETIN entry, per binary-mode context | 49,124 cy | 47,148 cy | −1,976 cy, 4.022% fewer; excludes six external harness cycles |
| Original by-value Board Tic image | 7,518 B | 7,518 B | 28 loads / 84 live instruction bytes become 84 padding bytes |
| Its full main through first GETIN entry, per context | 49,211 cy | 47,235 cy | −1,976 cy, 4.015% fewer; same timing boundary |

These startup measurements execute original Game initialization, rendering, real callers, and the original wait routine up to its first ROM entry. They are not full interactive or IRQ-inclusive application speedups. The 4,608-case renderer uses all 256 Cell byte values, cursor edges/all cursor bytes and mixed boards, with independent glyph/offset/ordered-write oracles and full actual parameter/JSR/RTS checks. Its 7-byte additional hardware call peak is unchanged.

The idiomatic image still loads 7,675 bytes; named static working storage stays 248 bytes (231 frame, 16 scratch, one runtime byte). All section spans and original data/parameter labels, zero-page policy/slots and software-stack settings stay. The by-value image still loads 7,516 bytes and retains 260 named working bytes. There is no target RAM or whole-PRG size saving in this round. Spreadsheet remains 35,058 bytes, byte-identical.

The retained 356-input census has two changed same-size application images, 354 exact PRGs and all 350 host runtime metrics exact. Original321 cumulative size/cycle history remains −6,526 B / −121,991 cy; the new renderer/startup series is separate. All 117 prior source archives are unchanged.

Thirty matched static/stack/default/real-call profiles have 7,070 fresh candidate cases and exactly match prior output/metrics. The four retained additions/mixed-compare static and stack sources have 256 identical cases per source per compiler (2,048 total), unchanged PRGs/cycles/working storage/ZP/HW/arena reserve/high-water. Both parameter conventions remain in size and performance analysis. No competitor parity or new like-for-like score is claimed.

## Verification and retained attempts

- 1,547 Zig tests and report tests; complete host 241 language passes / 571 compile failures / 9 runtime failures / 109 smoke cases; 74 section stripping roundtrips.
- Each complete Tic image has 1,658,371 paired native executions: full word base/byte pixel boundaries, full glyph and cursor/key grids, all 19,683 ternary boards plus invalid byte controls, and 32 full-main binary status contexts. Actual full parameter objects, AXYP/SP/PC, hardware peak, every ordered write (including hardware return/PHA slots), IO read journals, readonly Board and actual JSR/RTS bytes agree. No pair regresses. The original by-value Board ABI is retained.
- An additional real normal-source word packet has 4,194,304 pairs: all 65,536 inputs × 64 binary/decimal status contexts, full-word arithmetic oracle in binary mode and raw register/flags/HW journals in both modes. This is backend packet evidence, not a new source decimal contract. All three native groups total 7,511,046 pairs.
- Six actual application variants (unknown ASM, image/HW readers, IRQ vector, mutable word index, escaped alias) retain exactly the saved compiler's PRG. A corrupt actual ADC byte is rejected by native behavior proof. Existing unit negatives cover unknown layout, unresolved origins, alias/span overlap, foreign/interior entries, source observers and public/control barriers.
- Both old/current versions of BOTH complete applications pass their full normal-IRQ interactive VICE plan: invalid move, two-player X win, two-player draw, AI O win, AI dead draw. Four runs / 92 checked steps. Runtime/module controls remain 103 exact module/placement PRGs and 818 exact sidecars.

The initial small word-packet trial measured only 270 cycles per board; reusing the existing RAM availability pass raised the gain. Before promotion, the owned-object origin gap was identified and closed, low-memory IRQ vectors were excluded, and ordinary evidence was refreshed against the exact final compiler. Initial unit fixture formatting/syntax mistakes, an omitted runtime code span in the QA main runner, and the newly discovered second changed application were corrected in QA; failed logs remain. None were promoted compiler checkpoints. Original/candidate PRGs, inputs, raw measurements, source/native bindings, adverse checks, code snapshots and patches are retained.

## Carry forward

Use the scoped certificate with a concrete consumer. Highest immediate application opportunity remains the repeated pixelOffset/full-word address work in drawCell's nine-iteration loop. Extending beyond leaves requires explicit real-call target/control and hardware-stack visibility proof, not treating opaque calls or BRK as safe. Keep actual data origins and all incoming contexts; a scalar bound alone is never admission.

In parallel priority, consume existing recurrence techniques in private explicitly static interfaces, then declared stack frames, preserving complete source parameters/calls, offsets, arena capacity/traps, final values and public policies. The unchanged additions pair (static 920 B / 15,644,288 cy; stack 1,178 B / 27,344,896 cy) exposes substantial remaining loop/frame traffic. Rank the next change from real emitted packets and measured dynamic counts. Do not spend another round on enabling analysis without a measured consumer or hide prior short-trip/page regressions.
