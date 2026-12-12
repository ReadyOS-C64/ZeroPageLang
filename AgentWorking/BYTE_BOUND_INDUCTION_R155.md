# R155: byte-bound word induction

Canonical word counters starting at zero now use byte operations when their
actual machine guard compares against a byte bound. At body entry, the low byte
is below that bound and therefore at most 254. The exact unit latch cannot
carry into the high byte. The pass removes the high comparison, replaces
proved high-byte reads with immediate zero, and uses `INC low; CLV` at the latch.
The allocated word and its initial high-zero store remain. Public static roots,
parameter cells, return registers and frame shapes retain their contracts.

The proof checks every entry into the initialization/header/body/latch region
and every write in the body or its complete source-callee closure. Unknown or
recursive callees, alternate entries, noncanonical increments, decimal-mode
changes and unsupported SP changes retain the original lowering. Direct reads
must belong to ordinary storage; indexed reads require an owned 256-byte
footprint. This excludes reads that could observe moved code or unrelated RAM.
A byte bound may change between guards; invariance is not needed. An independent
whole-image shrink proof still checks control/address observers and layout.

This uses the existing D-clear source ABI. Removing the high ADC also removes
its overflow definition, so `CLV` preserves V=0 at the following guard. The
guard's LDA/CMP establishes A/C/N/Z again. Header X is retained unless the CFG
proves its output dead on every path. That query marks every selected old
header/latch instruction removed first, including nested loops and backedges;
it cannot use a disappearing LDX to justify removing another. Break/continue
targets and all existing labels remain. No new scratch labels are introduced.

The pass runs after private-leaf inlining and before word-low Y bridging.
Entirely static standalone programs qualify, including explicit static ABI
roots expressed with `callconv(.static)`. Software-stack/auto policies, modules,
placements and additional source exports keep fallback. There are no new
compiler flags, language constructs or memory-policy artifacts.

| Primary workload | R154 → R155 cycles | Fewer cycles | PRG bytes | Lifecycle hardware peak |
| --- | ---: | ---: | ---: | ---: |
| Static branching, 257 cases | 1,540,151 → 1,540,151 | 0% | 341 → 341 | 6 → 6 |
| Static leaf, 225 cases | 1,730,515 → 1,449,995 | 16.21% | 299 → 277 | 4 → 4 |
| Static nested, 225 cases | 3,526,500 → 3,246,396 | 7.94% | 421 → 399 | 6 → 6 |
| Stack branching, 257 cases | 1,699,697 → 1,699,697 | 0% | 363 → 363 | 6 → 6 |
| Stack leaf, 225 cases | 1,974,905 → 1,974,905 | 0% | 326 → 326 | 6 → 6 |
| Stack nested, 225 cases | 5,664,921 → 5,664,921 | 0% | 561 → 561 | 8 → 8 |

Static leaf/nested save 22 bytes each, or 7.36%/5.23% of their R154 PRGs.
All three stack images are byte-identical to R154. Working RAM stays
27/25/35 bytes for the static profiles and 24/19/19 for stack profiles. Timed
ZP stays 2/6 bytes respectively. Stack variants retain their $C800, 256-byte
arena and 3/6/19-byte written high-water marks. Static data, startup/teardown,
hardware peaks and all physical zero-page claims match. Code shrink also
reduces loaded RAM by 22 bytes in each improved image; resident data does not
shrink.

The separate default-entry static controls improve leaf 1,634,405 → 1,353,885
cycles and nested 3,430,518 → 3,150,189. Their sizes fall 251 → 229 and
373 → 351 bytes. Branching remains 272 bytes / 1,497,961 cycles. Those controls
keep working RAM 19/19/29, hardware peaks 6/4/6 and two timed ZP bytes. Their
stack images remain identical to the primary stack images. These policy
profiles remain separate from the explicit ABI benchmark results.

Relative to the unchanged R151 primary sources, static branching/leaf/nested
now save 12/37/37 bytes and 2.98%/26.18%/15.81% of cycles. This cumulative
comparison includes R152–155; it is not the gain from this pass alone.
The older three native calibration sources still reproduce their previous
images and timings across 626 fresh executions. No competitor ranking was
refreshed.

Verification passes 1,079 Zig tests, 14 report tests, 74 assembler/section
checks, the full 224 language-pass / 571 compile-fail / nine runtime-fail /
109 smoke host suite, and 2,828 primary/default matrix calls. Five new unit
tests cover initialization, bound/increment restrictions, counter writes,
aliases, indexed footprints, call closure, D/SP changes, X demand, nesting,
break/continue and stack-policy fallback. An earlier disabled-pass run fails
the positive selection tests, confirming they exercise the new implementation.

Native Peddle verifies 1,351,680 actual baseline/current entry pairs. The six
primary/default static benchmark images contribute 811,008, including the
unchanged branching controls. Four explicit static ABI roots contribute
540,672 more: plain counting, an early break, a continue path and the excluded
nonzero initializer. All byte counts run over sixteen incoming seed contexts
in binary mode. Every 16-bit seed also runs at count one in both D modes.
The 655,360 D1 pairs check exact prior/current behavior, not general source BCD
conformance. Binary tests use independent integer oracles.

Checks compare A/X/Y/P/SP, nonzero owner-relative writable cells, ordinary RAM,
ordered port events and live caller stack bytes across four SP contexts.
Only inactive hardware-stack bytes and executable image bytes are excluded
from RAM equality. Direct roots verify their complete A/X word return and flags
through RTS. The nonzero-initializer root is unchanged even in measured timing.
One combined VICE probe runs all three algorithms under real C64 interrupts
and checks a RAM result status; both steps pass.

Among the 338 prior host/extra images, two static ABI fixtures save 44 bytes
and 2,929 aggregate cycles; the rest match. The new boundary regression has
its own R154 baseline: 426 → 366 bytes and 48,837 → 30,119 cycles with twelve
assertions. The resulting 339-pair report totals −104 bytes / −21,647 cycles.
The original 321-program R137–155 total is now −2,227 bytes / −39,772 cycles;
both changed ABI fixtures belong to that original snapshot. All 339 input hashes, label
sequences, non-code section shapes and zero-page layouts match. All 103 saved
module/placement PRGs and 818 sidecar/disk artifacts remain identical.

Host compiler cost is separate from target CPU gains. Alternating final Debug
compiler `asm` subprocesses, after two warm-up pairs, show median leaf
79.465 → 83.107 ms (+4.58%) and nested 93.455 → 99.311 ms (+6.27%). Branching
is 88.047 → 88.030 ms. Spreadsheet, tic-tac-toe and stack controls change
−0.06% / +0.83% / +0.16%. There are ten measured pairs per small example and
three per larger/stack control, with raw dispersion retained. These local
samples include process startup and file writes; they are not a statistical
performance guarantee. The roughly 3.6/5.9 ms extra analysis on selected small
loops is an explicit tradeoff.

Frozen snapshots, implementation/test patch, exact compiler hashes, native
proof programs and raw host compile-time samples are in
`AgentWorking/optimization/round155-*`. Generated images and intermediate
candidates remain in `build/opt-after/round155/`. The final compiler SHA is
`c33dc378218f884c44b412cb18bae8bc2970b8eb2b12350a4c087cc3263482dc`.

Next target private parameter/copy traffic exposed by inlining. In the leaf
driver, retained stores/loads through `workload_step_state`, `input` and
`adjusted` remain inside every iteration. Prove actual machine reaching values,
all aliases, flag/register demand and observable storage before forwarding or
removing work. Preserve protected frames and source evaluation order. Keep the
stack controls in every measurement; they need a separate stack-aware proof.
