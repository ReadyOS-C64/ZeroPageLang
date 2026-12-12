# R157: binary word arithmetic with a zero low literal

Word add/subtract by a multiple of 256 now omits the low-byte arithmetic under
the existing D-clear source ABI. CLC establishes the high byte's carry input;
SEC establishes no borrow. The low value is unchanged. The high ADC/SBC still
defines C/V and the final PLA or low reload establishes the same A/N/Z.
Physical saves/restores, Y, frame bytes and stores remain. Zero itself, sign
boundaries and wrapping inputs qualify. Byte/nonzero-low recipes remain.

Static emission caches a source image-observer check and rejects inline ASM,
modules/loaders and placements. Literal or unknown pointers that could observe
the declared image retain fallback. The source observer scan alone is not an
ASM guard. This check is needed because emission precedes the later machine
shrink proofs. No source syntax, ABI, reservation or compiler flag is added.

CLC/SEC stays before PHA/TXA so Y-save selection still recognizes the packet.
The high-byte load pass now recognizes its shorter form too, retaining ordinary
operand, entry and image proofs. It can move the high RAM read to TXA as before.
No label counters change and no scratch labels are introduced.

The direct software-stack `slot + $xx00` path was already specialized. R157
extends general RHS-literal expressions such as `identity(value) + 256` and
recursive call results under the existing private frame/image proof. Operand
evaluation, RHS scratch publication and the FP-relative low-result store
remain. Only the known-zero arithmetic/read is removed. Both absolute and
FP-relative scratch paths are covered. Scratch slots and frame sizes remain;
commuted general stack expressions retain fallback for this increment.

| Primary workload | R156 → R157 cycles | Fewer cycles | PRG bytes | Lifecycle hardware peak |
| --- | ---: | ---: | ---: | ---: |
| Static branching, 257 cases | 1,538,095 → 1,520,053 | 1.17% | 333 → 329 | 6 → 6 |
| Static leaf, 225 cases | 1,384,325 → 1,362,885 | 1.55% | 265 → 263 | 4 → 4 |
| Static nested, 225 cases | 3,030,741 → 3,030,741 | 0% | 377 → 377 | 6 → 6 |
| Stack branching, 257 cases | 1,699,697 → 1,699,697 | 0% | 363 → 363 | 6 → 6 |
| Stack leaf, 225 cases | 1,974,905 → 1,974,905 | 0% | 326 → 326 | 6 → 6 |
| Stack nested, 225 cases | 5,664,921 → 5,664,921 | 0% | 561 → 561 | 8 → 8 |

The changed static profiles save two cycles per selected operation: branching
in its +256/+512 arms and leaf in +$8100. Existing stack benchmarks already
use direct slot/literal arithmetic, so their binaries remain identical. This
is not a claim that those stack profiles improve.

Separate default-entry controls improve branching 1,497,961 → 1,479,919 cycles
and 272 → 268 bytes; leaf 1,289,565 → 1,268,125 and 223 → 221 bytes. Nested
stays 333 bytes / 2,914,701 cycles. All stack controls match primary stack
images. Working RAM stays 27/25/35 bytes for primary static, 24/19/19 for stack,
and 19/19/29 for default static. Timed ZP stays two/six bytes for static/stack.
Stack reservations remain $C800–$C8FF, with written high-water 3/6/19 bytes.
Hardware peaks, startup/teardown, physical ZP claims and data layouts match.

Dedicated general-expression stack wrappers exercise new paths absent from
the older benchmarks. Across every word input, `identity(v)+256` saves four
cycles per wrapper, `identity(v)-$8000` three, `(identity(v)+1)+256` four,
and a depth-three recursive addition fifteen in the measured layouts.
The commuted control stays unchanged. These observed gains include layout
effects; binary values, flags, registers and software-frame contents match.
The new host regression also verifies an effectful operand executes once:
1,202 → 1,190 bytes and 3,099 → 3,051 cycles, with twelve intercepted assertion/
hit calls. Its R156 baseline is separate from the old corpus.

Of 339 older host/extra images, eight shrink 22 bytes and save 262 aggregate
stepped cycles; none grow or slow. Including the new regression gives 340
pairs, −34 bytes / −310 cycles. All input hashes, labels, non-code section shapes
and ZP layouts match. All 103 saved module/placement PRGs and 818 sidecar/disk
artifacts remain identical. The original 321-program R137–157 history is now
−2,903 bytes / −46,916 cycles. The older three native calibrations retain their
R156 sizes/timings over 626 fresh executions. Competitors were not re-ranked.

Against unchanged R151 primary sources, static branching/leaf/nested now save
24/51/59 bytes and 4.25%/30.61%/21.41% of cycles across R152–157. These are
cumulative internal results, not R157's gain alone.

Verification passes 1,090 Zig tests, 14 report tests, the full 225 language-pass /
571 compile-fail / nine runtime-fail / 109 smoke suite, and 74 assembler/section
round trips. Five new units cover both arithmetic directions, commutative static
literals, byte/nonzero-low fallback, code/ASM observers, general stack stores
and the shorter high-load bridge. Disabling the implementation fails three
positive tests. All 2,828 primary/default matrix calls pass independent oracles
and trace/footprint checks.

Native Peddle executes 2,781,184 baseline/current pairs. Twelve actual
primary/default images, including both calling conventions, contribute 835,584
binary pairs: every word seed at count one plus sixteen edge seeds at every
byte count. Full benchmark A/X/Y/P/SP, ordered port events, owner-relative
storage, ordinary RAM and live caller bytes match. Software SP/FP are initialized
as startup does. The first expanded stack run omitted that setup: old and new
images agreed but both failed the oracle. The harness failure is retained,
corrected, and the complete twelve-image sweep rerun.

The other 1,945,600 pairs execute 21 protected CLI entries: sixteen add/sub roots
for 0, $0100, $7F00, $8000, $8100, $FF00, $0101 and $FFFF, plus five general/
recursive stack wrappers. Every entry covers all 65,536 binary inputs with an
independent integer oracle. Four hardware SP contexts, nonzero cells, actual
software SP/FP, exact registers/flags, hardware peaks and ordinary RAM including
software-frame contents match. Only executable image bytes and inactive
hardware-stack bytes are excluded; live caller bytes remain checked. The deepest
synchronous probe reaches eight hardware bytes at an eight-byte entry context
without corrupting its caller.

Across both groups there are 2,211,840 independent binary oracles. Primitive
D1 checks add 569,344 pairs: low-zero operations use valid BCD low bytes;
unchanged nonzero-low controls cover every word. High bytes remain unrestricted.
General stack expressions and benchmark arithmetic use D clear. Removing ADC #0
under arbitrary D1 would change invalid-BCD inputs, so general decimal
equivalence is not claimed. Binary source semantics authorize this optimization.

Two VICE plans pass four steps under real C64 interrupts. One runs the three
existing algorithms; the other checks wrapping general stack add/sub and
recursion, with paired assembly confirming selection. Native low-SP tests are
synchronous; VICE uses normal C64 startup and hardware-stack space.

Indicative final Debug `asm` medians: branch 88.323 → 88.490 ms (+0.19%), leaf
82.994 → 83.033 (+0.05%), nested 99.309 → 99.312 (+0.003%). Spreadsheet changes
+0.58%, tic-tac-toe −0.06% and the stack control −0.34%. Alternating phase order,
two discarded warm-up pairs, ten measured pairs per small example and three per
larger/stack control retain raw dispersion. These local subprocess samples do
not establish a statistical host-speed claim.

Frozen snapshots, implementation/tests, native programs, compiler hashes, VICE
and host-cost evidence are in `AgentWorking/optimization/round157-*`.
Artifacts/intermediate failures remain in `build/opt-after/round157/`.
Final compiler SHA:
`0d9e721055b7446621636b9f7140cc0dae33cf187dfbe784d9e4abcfc20a33b0`.

Next eliminate literal RHS materialization after nontrivial stack expressions
under a closed private-frame/image proof. Evaluate the ordinary operand once
and use immediate arithmetic; preserve protected frame sizes initially. Omitted
scratch contents require an actual lifetime/no-observer proof and explicit
native comparison scope, not a blanket software-stack mask. Mirror a later
slot reduction in planning/emission, recompute contexts and recheck tight
capacities. Keep general/recursive and all original static/stack profiles.
