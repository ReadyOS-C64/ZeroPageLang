# R156: available values in A/X/Y and ordinary RAM

The late optimizer now numbers available byte values across A/X/Y, literal
bytes, canonical RAM cells and copies. It can replace ordinary loads with
TAX/TAY/TXA/TYA or a known immediate. A repeated load whose register already
holds the value can disappear when its N/Z outputs are dead. Every store and
allocated frame remains, including protected static ABI roots. No source
syntax, memory setting or compiler flag is added.

This follows [Oscar64's native register/value-forwarding approach](https://github.com/drmortalwombat/oscar64/blob/443e3232275d43e02928c5f39681ccf4186afeb8/oscar64/NativeCodeGenerator.cpp), inspected in
`NativeCodeInstruction::ValueForwarding` and
`NativeCodeBasicBlock::RegisterValueForwarding` at pinned revision
`443e3232275d43e02928c5f39681ccf4186afeb8`. ZeroPage uses its own canonical storage
and CFG proofs rather than adopting Oscar64's register allocation or ABI.

Value identities describe bytes, not the cells that once held them. An
overlapping write invalidates memory facts without changing an old register's
value. Copies can establish several cells with the same value. RMW operations
invalidate the written byte; disjoint bytes remain available. Calls, labels,
control edges, stack operations, mode barriers and unknown memory effects reset
facts. A full frame must fit permanently visible RAM: a write beneath BASIC or
KERNAL ROM cannot justify replacing a subsequent visible-ROM load.

Transfers and immediate substitutions reproduce the original register and
N/Z result exactly and preserve C/V/I/D/SP. For redundant loads, all tentative
removals are marked before any N/Z demand query. A disappearing load cannot
certify another's flags dead, including around a backedge. Rejected candidates
are restored; restoring an N/Z kill cannot weaken an accepted dead-output proof.
The pass does not depend on D being clear. All stores and their order remain.

Selection runs late, after the existing word-save/store and addressing passes,
so it preserves their larger opportunities. An independent whole-image shrink
proof still rejects code/address observers, opaque assembly, unclosed scopes
and unsupported layout. Entirely static policies qualify. An unused software
arena reservation alone is allowed because it leaves actual frames static;
actual stack/auto policies, modules, placements and additional source exports
remain guarded. This also preserves the existing assembly-neutral all-static
arena test.

| Primary workload | R155 → R156 cycles | Fewer cycles | PRG bytes | Lifecycle hardware peak |
| --- | ---: | ---: | ---: | ---: |
| Static branching, 257 cases | 1,540,151 → 1,538,095 | 0.13% | 341 → 333 | 6 → 6 |
| Static leaf, 225 cases | 1,449,995 → 1,384,325 | 4.53% | 277 → 265 | 4 → 4 |
| Static nested, 225 cases | 3,246,396 → 3,030,741 | 6.64% | 399 → 377 | 6 → 6 |
| Stack branching, 257 cases | 1,699,697 → 1,699,697 | 0% | 363 → 363 | 6 → 6 |
| Stack leaf, 225 cases | 1,974,905 → 1,974,905 | 0% | 326 → 326 | 6 → 6 |
| Stack nested, 225 cases | 5,664,921 → 5,664,921 | 0% | 561 → 561 | 8 → 8 |

The static profiles save 8/12/22 bytes and 283,381 aggregate cycles. Branching
loses repeated pointer-high initializers at its boundary. Leaf replaces the
inlined input reload with TYA and removes its high reload; nested removes five
word-high reloads in its hot helper path. The counter's literal zero can also
use TXA. All of their stores and frame cells remain.

Working RAM remains 27/25/35 bytes for static and 24/19/19 for stack. Timed ZP
remains 2/6 bytes respectively. Stack variants keep the $C800, 256-byte arena
and 3/6/19-byte written high-water marks. Hardware peaks, physical ZP claims,
startup/teardown and non-code section shapes match. Loaded RAM falls by the
PRG byte savings; resident data does not shrink. All stack images are identical
to R155.

Default-entry controls remain a separate policy profile. Static branching
stays 272 bytes / 1,497,961 cycles. Leaf falls 229 → 223 bytes and
1,353,885 → 1,289,565 cycles; nested falls 351 → 333 bytes and
3,150,189 → 2,914,701. Their working RAM, two timed ZP bytes and 6/4/6 hardware
peaks match. Default stack images match primary stack images.

Against the unchanged R151 primary sources, static branching/leaf/nested now
save 20/49/59 bytes and 3.11%/29.52%/21.41% of cycles across R152–156.
These are cumulative internal results, not this pass's gain alone. Fresh
older native calibrations also improve: odd-factor 313 → 308 bytes and
115,673 → 114,101 cycles; bounded reduction 635 → 629 bytes and
128,394 → 128,262. Page-copy stays 495 bytes / 46,499 cycles. All 626 old
calibration executions pass. Competitors were not rebuilt or re-ranked.

Of 339 paired host/extra images, 72 shrink by 657 bytes in total. Forty-seven
run faster, three run slower and the rest retain their measured cycles. The
net stepped-cycle reduction is 6,882. The original 321-program R137–156 history
is now −2,881 bytes / −46,654 cycles. Later fixtures remain separate in the
structured history. All 339 source/input hashes, label sequences, frame shapes
and ZP layouts match. All 103 saved module/placement PRGs and 818 sidecar/disk
artifacts remain identical.

The three size/timing tradeoffs remain explicit:

| Fixture | PRG delta | Cycle delta | Independently traced cause |
| --- | ---: | ---: | --- |
| Scalar bounded reduction | −8 B | +8 | Eight extra taken-branch page penalties |
| Struct values | −2 B | +10 | Ten extra indexed-read page penalties |
| Loops/calls/conditions | −3 B | +1 | One extra taken-branch page penalty |

Six actual source replays reproduce the frozen metrics and assertions, including
hit-count hooks. Structural cycle buckets are unchanged in all three; the
smaller instructions were outside their timed hot paths. The slowdown follows
from changed code/data page placement. These cases are retained, not omitted
from the net results. No alignment padding was added to hide them.

Verification passes 1,085 Zig tests, 14 report tests, 74 assembler/section checks,
the full 224 language-pass / 571 compile-fail / nine runtime-fail / 109 smoke
suite, and 2,828 primary/default matrix calls. Six new unit tests cover legal
transfers, constants, copied values, canonical aliases, overlapping/RMW writes,
live flags, mutually disappearing N/Z kills, barriers, ROM visibility, roots,
unused reservations and real stack-policy fallback. A disabled implementation
fails five positive tests. Twelve older checks exposed instruction/composition
expectations and the unused-arena gate. Those expectations now include the new
late pass and the arena gate reflects actual static frame policies; earlier
phase-specific proofs remain independent. The complete suite then passes.

Native Peddle executes 4,535,104 baseline/current pairs. The primary/default
static images contribute 832,320; direct static count/break/continue/fallback
roots contribute 557,056. Binary mode covers every byte count and all 16-bit
seeds at count one. Decimal mode extends count coverage where the old program
terminates. The branching driver's existing ADC byte latch cycles through BCD
values from $00 through $99; D1 counts 154–255 cannot terminate. Its 3,264 such
edge cases across two profiles are excluded and the original execution-limit
failure is retained. This is outside the D-clear source ABI. Other profiles
cover every byte count in both modes.

The remaining 3,145,728 pairs execute 24 actual rewrite windows assembled with
pinned 64tass: twelve selected transformations and twelve fallback controls.
They exhaust all initial A/X byte pairs in D0/D1, vary Y/status and five owned
RAM bytes, and use four entry-SP contexts. Storage precedes code so its actual
addresses remain fixed. Full ordinary RAM, live caller bytes, A/X/Y/P/SP and
IO/port bus order match. Executable byte ranges and inactive hardware-stack
bytes are excluded; all stores remain. The windows complement actual CLI
source measurements. Across all native groups there are 2,265,920 D1 pairs;
they check machine equivalence without introducing a source BCD contract.
One combined VICE plan executes all three algorithms under real C64 interrupts,
checks its RAM result and passes both steps.

Host Debug `asm` cost is recorded separately. Alternating pairs after two
warm-up pairs show branch 84.078 → 89.774 ms (+6.77%), leaf
79.829 → 84.248 ms (+5.54%) and nested 96.003 → 101.668 ms (+5.90%).
Spreadsheet changes −0.69%, tic-tac-toe +5.20% and the stack control +0.52%.
Ten measured pairs per small example and three per larger/stack control retain
raw dispersion. These local subprocess samples include startup and writes,
and do not establish a statistical guarantee. The analysis cost is a measured
tradeoff; parsing/analysis reuse remains a host-performance opportunity.

Frozen snapshots, compiler hashes, implementation/test patch, native proof
programs, page-penalty replays and host-cost data are in
`AgentWorking/optimization/round156-*`. Generated artifacts and failed
intermediate checks remain in `build/opt-after/round156/`. Final compiler SHA:
`23441efd9ebd80df5479e7105df1b961619bb03141a5cd63a71fb80e243fceb1`.

Next specialize binary word arithmetic whose literal low byte is zero.
`emitImmediateBinaryMath` still emits CLC/ADC #0 or SEC/SBC #0 on the low byte
before the high operation. Under the existing D-clear source ABI, preserve the
low value, establish carry/borrow directly for the high byte and retain final
A/X/NZ/C/V, evaluation order and stack behavior. Test the entire word domain,
boundary literals and actual static/stack call paths. Ambient-D differential
checks need their own stated scope: the proposed arithmetic specialization
uses the source binary-mode contract. Private store elimination and CFG-wide
available values remain separate future work with observer/join proofs.
