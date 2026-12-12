# R190: readonly snapshots from retained caller publications

The compiler now recognizes a complete adjacent caller STA/STX publication
immediately before the redundant formal STA/STX snapshot. This complements the
existing LDX/LDA recipe after earlier forwarding has removed reloads. It keeps
the caller publication, all register/flag producers, hardware operations and
logical source events. Only the certified formal stores and exact private word
allocation disappear. No source language or calling convention changes.

| Same-source R189→R190 | PRG bytes | Protocol cycles | Working RAM |
| --- | ---: | ---: | ---: |
| Original primary static nested |312→304|2,144,341→2,058,709|29→27 B|
| Original default-entry static nested |301→293|2,477,869→2,392,237|25→23 B|
| Existing nested static assertion fixture |231→223|12,677→12,293|2 fewer bytes|

Primary nested improves3.993% cycles and2.564% size; default-entry improves
3.456% cycles and2.658% size. Each removes six code bytes and two allocated data
bytes. Every sampled case saves exactly eight cycles per executed iteration,
with no net page effects. The other12 original primary/default/expression
profiles, all six public profiles and all four retained R189 parameter profiles
are identical. Static and stack sources remain first-class examples and both
conventions stay in performance/size/memory analysis. No source is rewritten to
make the optimization appear. The original stack nested stays397 B/3,199,183cy.

The345-pair general corpus changes only the existing nested static fixture:
8 B/384cy, including2 data bytes. The321 exact-input pre-optimization R137 rows
now total-5,502 B/-72,251cy. Calling-profile totals remain separate from that
corpus. The pinned R185 Oscar64/Prog8 comparison stays historical; no new
competitor ranking is claimed.

## Proof and verification

Both complete producer bytes must precede the full formal snapshot, with no
interleaving, label, call or register change. Independent source/type/ownership,
canonical disjoint word allocations, complete reference/address escape closure,
private all-static and public/module/DLL/placement/observer guards remain.
Source equality starts after both caller bytes are published and lasts through
later arguments and all inlined reads. Balanced PHA/PLA remains physically
intact; SP/flag-stack/control/unknown-alias/source-mutation barriers remain.
Logical snapshots retain their values after subsequent caller publications.

- 1,331 Zig tests and14 report tests pass. Full host:230 language passes,
571 compile failures,9 runtime failures,109 smoke cases.74 section fixtures pass.
- 139,264 fresh primary/default nested source pairs cover all word seeds at
count1 and16 edge seeds at all byte counts in four hardware-SP contexts. The
unchanged strong engine repeats those same139,264 pairs, checking all256
hardware bytes and ordered hardware-stack bus events as well as raw A/X/Y/P/SP,
actual calls, typed source snapshots, ordered reads and ordinary RAM. Arithmetic
uses the existing D-clear ABI; repeats are not additional distinct domains.
- Exact image/source/protocol identity transfers cover6,258,688 unchanged
private,1,597,440 public and278,528 retained parameter pairs. These are not fresh
executions. Retained aliases are re-bound in both phases, including actual
source read addresses and stack-to-static FP-link checks.
- 26 broken publication premises and eight corrupted runtime read protocols
reject; two positive controls retain arbitrary A/X publication and later caller
writes.27 retained stack/protocol/bridge negatives reject with four positive
controls. Six stale protocols reject; an extra PHP/PLP trace rejects and eight
hardware identity categories pass. No comparator source or binary changes.
- 48 paired instruction traces cover primary/default plus four retained
parameter profiles atFFFF and0/1/255 counts.36 separate original layout traces
verify all branch/index page costs. The complete changed corpus trace reproduces
host cycles/instructions/interceptions and word assertions: both removed stores
execute48 times, explaining384 cycles. Actual STA/STX opcodes, operands and
three-byte widths come from byte-identical label-annotated assembly.
- Focused normal-interrupt VICE passes two steps atFFFF/255 against independent
nested result62459.103 module/placement PRGs and818 sidecars/disk images remain
identical. ZP claims/access sets, software reservations/written high water and
hardware peaks remain equal.

Debug host compilation medians in ten alternating-order samples increase2.26%
for the affected nested source; branch/leaf vary+0.21%/+0.13%. Larger controls
use three samples and vary-0.10%/+0.59%; stack controls vary-0.52% to+0.23%.
These local host costs are separate from target CPU gains; raw samples remain.

Compiler SHA: `f8d1773cbaf53d15aa02f8b77ef78aacb346fa4dc98d5b9c32c3373592e4a607`.
See [the immutable record](optimization/round190-forwarded-parameter-alias.json),
[before](optimization/round190-before.jsonl),
[after](optimization/round190-after.jsonl) and
[implementation](optimization/round190-implementation.patch).
