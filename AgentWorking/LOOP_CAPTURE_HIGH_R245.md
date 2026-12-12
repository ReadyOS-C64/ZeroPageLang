# R245: full-word loop capture high-zero publication

Both complete Tic renderers save exactly 450 cycles per Board over all 4,608
retained samples: 1.417%/1.411% fewer cycles, no sampled regression. The full
source usize capture word, low writes, frames and every real call remain.
Normal source images supply these timings; separately seeded private-frame
stress images are not benchmark evidence. Frozen record and installation
evidence determine acceptance. Broad goal active, main thread only.

## Target transformation

`loop_capture_high.zig` reuses the complete regional source/native/origin/control
certificate and R242/R243's explicitly sized protected objects, closed-call
write invariance and source-bound indirect store packets. Admit only an actual
positive literal range 2..255 with exact zero counter initialization, header,
latch, all-entry and complete two-byte capture storage. The original capture
packet must be `STA capture.low; LDA #0; STA capture.high`, with its original
capture note. Counter and capture words are separate complete objects; pointer
words, counter and capture high byte must survive every body/transitive effect.
Unknown/alias/public/configured/stack/module/DLL/physical observers fall back.

Place one `STA capture.high` after the original counter-high initialization,
while A is already zero. The only crossed operations are the certified header
and disjoint low capture store, so no earlier read can observe the publication.
Delete the repeated high store. Delete its LDA-zero producer only when actual
A/N/Z outputs die before any consumer; otherwise keep that producer, as a
dedicated adverse test requires. C/V/D/I/X/Y/SP remain unchanged. Exact retained
branch endpoints move 0,+3 or−2 bytes and every signed span must be non-growing.
Two net instruction bytes become explicit tail fill, preserving allocations.
No new labels/counters/source events or syntax/ABI exceptions are introduced.

Each successful rewrite removes one original body publication packet. Rebuild
the shared certificate and continue across all eligible loops; a two-private-
helper fixture verifies that this is not a one-benchmark/first-loop-only pass.
Range captures remain actual usize/2-byte hidden slots, independently obtained
from the shared source frame planner and bound to physical `.word` storage.
No capture/parameter type narrowing or allocation change is used. The current
language already rejects range end256 as `UnsupportedForRange`; retain that
frontend rejection rather than adding syntax during optimization work.

## C64 measurements and memory

| Complete application | R244 renderer cycles | R245 | Fewer |
|---|---:|---:|---:|
| Original, 4,608 boards | 146,308,554 | 144,234,954 | 1.417% |
| Idiomatic, 4,608 boards | 146,932,214 | 144,858,614 | 1.411% |

The existing labeled54 valid-game samples improve 1,699,614→1,675,314 and
1,709,172→1,684,872 cycles (1.430%/1.422%, all54 improve). This is a subset,
not another timing run or all legal states. Startup to actual first GETIN
39,056→38,606 and 39,036→38,586. Deterministic ROM-stub key totals improve
30,523,902→30,182,352 and 30,504,453→30,162,903. Keep that environment scope
separate from actual interactive KERNAL/IRQ behavior. All741,347 helper samples
per app are unchanged. No whole-game elapsed speed claim is made.

PRGs remain7,518/7,677 bytes, working allocation260/248 bytes, full capture
word2 bytes. Existing fill totals420→422 and469→471; prior45B interior NOP
padding stays. No loaded PRG/RAM, arenas/capacity/frames/ZP or hardware-stack
saving. Peaks remain renderer7, startup11, key-replay16, isolated-helper3.

## Host verification throughput and cleanup

The exact same final compiler source is built Debug and ReleaseSafe, retaining
runtime safety checks. Three alternating-order end-to-end compile/assembler
samples for all three complete apps and four original static/stack paired
benchmarks give42 exact PRG/assembly/labels/normalized-map emissions. Five
same-input rejection diagnostics are exact. Representative median seconds:

| Input | Debug | ReleaseSafe | Debug/Safe |
|---|---:|---:|---:|
| Spreadsheet | 8.515 | 1.031 | 8.26× |
| Original Tic | 4.706 | 0.582 | 8.09× |
| Idiomatic Tic | 5.751 | 0.725 | 7.94× |
| Four static/stack pairs | 0.366–0.525 | 0.029–0.047 | 11.27–12.56× |

Local samples, not guaranteed throughput or C64 cycle gains. Per-process Darwin
peak RSS is retained: approximately30.0→11.1MiB for Spreadsheet,16.5→9.5MiB
and17.9→10.4MiB for Tic. Full ReleaseSafe unit verification takes about112s
including59s compilation/52s execution, but reports5G execution peak RSS versus
the prior Debug suite's1G. The test sets differ (1,610 versus1,604), so this
is a run comparison, not an isolated attribution of RSS growth to build mode.
Preserve the observed test-driver memory requirement;
normal CLI compile peaks are separate. ReleaseSafe builds themselves take
about43s versus8s Debug, amortized across subsequent checks.

The isolated checked ReleaseSafe Peddle host runner executes both complete host
suites with the exact final compiler: Debug runner147.25s versus ReleaseSafe
22.58s, all350 target metric rows and241/571/9/109 outcomes identical. The
source/runner profile and input hashes are retained. Future verification can
reuse this checked runner profile; no source flags or project build defaults
are changed. Keep targeted Debug allocation/ownership regressions alongside it.

The comparison exposed an existing allocation leak when a test6502 assertion
expression was parsed but its closing token was rejected. Debug printed the
allocator leak while ReleaseSafe did not print that report. A new Debug test
first reproduced one leaked expression allocation from the existing unsupported
`array_address_of.zp64` fixture. `parseTest6502Stmt` now frees the completed
call on closing-token errors via the existing AST destructor. The Debug test
then passes without leaks; unsupported syntax and its diagnostic stay rejected.
This is error cleanup, not new language support or hidden diagnostics.

The selected installed host profile is ReleaseSafe normal CLI
`a01548584cbd5461c8bf2396c66d076233f4aa831d61035d2c7f46918119a8ad`;
same-source Debug is `2f99bbb86b35332c1bb56cc7c1aae8c1969be57ca6b8c27b715aa133cd927a9c`.
This host Zig build choice is distinct from ZeroPage optimization/source options.

## Behavior and audit evidence

Five capture tests cover actual complete sources/types/calls/full words, bad
counter/capture/entry/alias/callee effects, A-observation producer retention,
multiple loops and source/public/observer/unsupported-range rejection. The
separate cleanup test reproduces/fixes the leak.1,610 full ReleaseSafe unit
tests and Debug targeted regressions pass, along with full host and74 section
checks. One settled two-app interactive VICE batch covers46 steps with actual
IRQ/KERNAL/keyboard/screen/color/border behavior.

The real CLI loader/shared stage binds pre-capture output to accepted R244
normal assembly and the selected rewrite to final CLI output. Independent
whole-instruction reconstruction permits exactly the one inserted store,
two deleted body instructions and2B tail fill. All other native instructions,
source notes/labels, source objects/frames/tables/entries and normalized maps
remain exact. Every JSR is annotated/reassembled; only two private call PCs
move−2 bytes per app, and all actual own return payloads remain checked.

Reuse the exact unmodified prior Peddle checker with an independently bound plan
selecting ONE actual capture-word high byte for a separate exact ordered
value-change journal. Historical native JSON fields `private_formal_*` refer
here to that capture byte, not an ABI parameter. Every actual full typed formal
is still checked, every capture low write stays ordered, all other source/HW
writes match, and raw source AXYP/SP/full final data remain exact. The1,492,518
normal-image pairs observe all31 functions per app with independent Board
oracles. Selected physical high writes874,638→97,182; default initial zero
produces no value changes. Raw hardware pages may differ in the two relocated
return-PC roles; source PHA/PHP and actual own return bytes are not masked.

Additional stress copies change exactly one non-code private capture-high
initial byte to1 or255 in BOTH before/after images.18,432 extra full-source
pairs pass and preserve each first zero value transition. These are explicit
initialization robustness cases, never original-CLI performance claims.
Missing publication, wrong-register publication and callee-clobber faults fail
against those nonzero seeds, so the default zero data cannot hide a missing
initialization. All seed/fault artifacts and logs remain in the audit.

All34 original static/stack profile/paired sources are fresh byte-exact controls,
with7,070/2,048 prior accepted timings explicitly reused.117source/ABI/arena/ZP
artifacts,103module PRGs/818sidecars and every historical short-case regression
remain. Of356 corpus inputs only the two full app images change at fixed sizes;
all350 host timings/354other images stay exact. Original321 history remains
−6,654B/−124,290host cycles;35additive inputs remain separate. Spreadsheet
uses a fresh saved-R244-CLI baseline because it has no retained per-input digest
in that corpus; the Tic baselines are saved exact-input R244 artifacts.

## Next work

Use measured output and faster checked verification to take private pure-helper
high-store coalescing next. Pixel helper X holds the current word high through
both row checks; three earlier STX publications can potentially become one at
the merge before lookup TAX. Prove all-path X/high equivalence, first actual
read/postdomination, private lifetime/no observer/escape, exact final RAM/full
CPU/formals/other writes. This can delete non-idempotent intermediate writes,
so equal-value-change comparison is insufficient: require independently bound
actual read/observation equivalence rather than simply excluding a byte.
Estimate roughly324cycles/Board from average eliminated high stores, with
possible layout/short-case costs to retain explicitly; no gain claim yet.

Compare broader recurrence/stack setup and the existing single-call leaf
inliner admission next. Explicit static/callconv roots must retain real calls
for ABI benchmarks; stronger inlining/threading needs an explicit logical
SP/HW-return/observation certificate. Capture/counter aliasing or dropping
storage also needs actual no-out-of-loop-reference/escape proof; do not assume
Zig lexical lifetime from grammar alone when backend binding lookup/storage
can remain function-wide. Large application/size gaps remain; goal stays active.
