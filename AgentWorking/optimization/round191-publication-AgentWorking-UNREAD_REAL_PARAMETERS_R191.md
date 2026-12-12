# R191: remove unread byte formals at real private calls

The compiler removes a byte parameter's memory store and allocation when the
private callee already uses incoming registers and never reads that slot. The
real JSR, entry, return paths, register/flag producers and complete logical
parameter snapshot remain. This runs after entry forwarding and only examines
one-byte formals at unique, closed, all-static call sites. It changes no source
syntax, calling convention or public interface.

| Same-source R190→R191 | PRG bytes | Protocol cycles | Working RAM |
| --- | ---: | ---: | ---: |
| Original primary static branch | 314→310 | 1,387,169→1,338,769 | 27→26 B |
| Original default-entry static branch | 256→252 | 1,371,235→1,322,835 | 19→18 B |
| Existing static branch assertion fixture | 158→154 | 8,738→8,418 | 1 fewer byte |

Primary/default cycles improve 3.489% / 3.530%, respectively. Each saves three
code bytes, one allocated data byte and four cycles per call: 48,400 aggregate
cycles in each original profile, with no page effect. The other 12 original
primary/default/expression rows, six public profiles and four retained R189
parameter profiles are identical. Stack branch remains 342 B / 1,551,624 cycles;
static leaf/nested retain 230/304 B and 955,525/2,058,709 cycles. Both conventions
remain measured from unchanged first-class source declarations.

Eight of 345 corpus pairs improve: 36 PRG bytes / 356 cycles, including nine
allocated data bytes. Nine removed stores execute 88 times: 352 instruction
cycles. The block-expression fixture separately loses four branch-page cycles;
its additional gain is layout, not another deleted instruction. Seven fixtures
save four bytes each; the flags/branches fixture saves eight. Every reached
scalar assertion and hit-count oracle is independently checked in complete
instruction traces matching the host's cycles, instructions and interceptions.
The common 321 exact-input R137–R191 rows now total -5,538 B / -72,607 cycles.
Calling profiles remain separate from those corpus totals. No new competitor
ranking is claimed; the R185 Oscar64/Prog8 comparison stays historical.

## Proof and verification

One complete byte publication must occur immediately before the unique real
JSR, in its source caller. There must be exactly one owned callee entry and no
other call, inline site, tail entry, address escape, alias, mutation or read of
the formal. Its typed ordinary-RAM allocation must be canonical, unique and
exactly one byte. Existing image/hardware-observer, private all-static and
public/configured/module/DLL/placement guards remain. The earlier local and
inline modes retain their scope. Logical source snapshots keep the actual old
store register/value/order even after physical storage disappears.

- 1,335 Zig tests and 14 report tests pass; four new unit/backend tests cover
real branched entries, raw producers, uniqueness/adjacency, roots and aliases.
Full host: 230 language passes, 571 compile failures, nine runtime failures,
109 smoke cases. All 74 section fixtures pass.
- 139,264 fresh primary/default branch pairs cover every word seed at count one
and 16 edge seeds at every byte count in four raw hardware-SP contexts. The
unchanged strong engine repeats those same pairs. Checks retain raw A/X/Y/P/SP,
actual calls/returns, typed source values and snapshots, ordinary RAM, all 256
hardware bytes and ordered hardware-stack bus events. Source arithmetic uses
the existing D-clear ABI. Repeats are not additional distinct input domains.
- Exact image/source/protocol identity transfers cover 6,258,688 unchanged
private, 1,597,440 public and 278,528 parameter pairs. These are not fresh
executions. Retained word aliases keep their full both-phase snapshot/read
certificates and saved-FP bridge checks.
- 28 broken real-call premises reject, including direct/numeric/indexed and
known/unknown indirect aliases and possible wrong-page reads. Four corrupted
runtime snapshot protocols reject in the core/strong engines; two positive
controls preserve arbitrary producers and disjoint addressing. Another 27
retained stack/protocol/bridge negatives reject with four positive controls.
Six stale protocols reject; an extra PHP/PLP trace rejects and eight hardware
identity categories pass. No comparator source or binary changes.
- Supplemental closure covers all ten changed profile/corpus programs and 11
real byte formals. Independent complete-source declarations and actual
assembler addresses bind direct accesses, full indexed intervals, literal
indirect addresses interpreted from real main/calls and possible wrong-page
reads. Test labels reassemble byte-identically and decode actual JSR opcodes
and targets in both phases. Unknown indirect bounds still reject.
- 48 paired primary/default/parameter traces and 36 separate layout traces cover
FFFF and zero/one/255 counts. Eight complete corpus traces account for every
removed store and page effect. Each retained opcode count, including hardware
pushes/pops, agrees.
- Focused normal-interrupt VICE passes two steps at FFFF, sample 17, count 255,
checking the independent branch result 8380. All 103 module/placement PRGs and
818 sidecars/disk artifacts remain identical. ZP claims/access sets, software
reservations/high water and hardware peaks remain equal.

Debug host compile medians increase 6.71% for branch, 2.75% for leaf and 0.23%
for nested in ten alternating-order samples. Larger controls use three samples:
spreadsheet -0.39%, game +4.08%; stack controls +1.03% to +1.87%. Raw samples and
concurrent-load limits remain in the record. These host costs are separate from
target CPU gains and should guide a later proof-analysis cost pass.

Compiler SHA: `767f08277dbc51315e4d4255047b94093f32f7c81094375411cc634257e9b3f0`.
See [the immutable record](optimization/round191-unread-real-parameters.json),
[before](optimization/round191-before.jsonl),
[after](optimization/round191-after.jsonl) and
[implementation](optimization/round191-implementation.patch).
