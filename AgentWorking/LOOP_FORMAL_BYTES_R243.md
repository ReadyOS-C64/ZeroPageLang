# R243: invariant byte formals across a real prefix call

The actual complete original and idiomatic Tic renderers save 1,476 cycles
per board, respectively 4.425% and 4.407% versus installed R242, with no
sampled regression. The immutable original sources, source types, complete
static frames and every real call remain. This is target-aware loop-invariant
code motion of actual private parameter publication, extending R242's word
consumer. Acceptance is determined by the frozen round record and installation
evidence; the broad optimization goal remains active, main thread only.

## Transformation and proof

`loop_formal_bytes.zig` reuses the existing complete application certificate,
positive constant range/all-entry/counter/branch-span checks, pointer-origin
proof, full native write invariance and closed transitive-call analysis. Its
source shape is a mandatory offset-producing call followed by an if whose
condition calls a private three-byte-parameter helper; the first two arguments
are invariant source identifiers. Byte includes the supported enum/bool types.
No function names, benchmark values or nine-iteration assumption are hardcoded.
The count must be 2..255; unsupported/unproved shapes retain ordinary output.

The exact ordinary packet stages all three argument values to distinct compiler
scratch bytes, then publishes the three formals and calls the original helper.
Keep all initial source loads and scratch stores and the last formal store/JSR.
Delete five instructions: load scratch0/store formal0, load scratch1/store
formal1, load scratch2. Publish formal0/formal1 with four ordinary instructions
before the original zero counter initialization, after the existing word hoist.
The retained last argument load/store supplies identical A/NZ at the remaining
formal store and JSR. C/V/D/I/X/Y/SP remain exact. Initialization kills preheader
A/NZ before any loop consumer. All source event notes/labels remain ordered.
The 15-byte deletion minus 12-byte insertion becomes three bytes of explicit
tail padding. Every literal branch span is non-growing. No public/ABI/frame
change, call elimination, source narrowing or new optimization flag is involved.

New `Prefix` proof checks every actual native instruction of the linear loop
prefix and every instruction in transitive admitted private callees. It rejects
any read OR write of the early-published bytes, unknown/numeric/indirect effects,
MMIO, recursion and unsupported modes. Guarded indexed readonly lookup reads
reuse the original source/native guard/count/owner certificate. The complete
table window must be disjoint. Additionally, an NMOS page-crossing indexed read
can issue a dummy read before the table: targets must be complete later frames
in the same monotonic RAM segment, so neither the guarded final read nor its
possibly earlier dummy address can reach them. Ordinary object disjointness
alone would be insufficient. A source-reordering test retains the real guarded
lookup/certificate but puts the targets earlier and requires fallback.

The word consumer's proof helpers now accept each protected object's explicit
width and explicit skipped publication stores. Its original two-byte guards
and outputs stay, rather than widening an ordinary byte into adjacent storage.
All source/target bytes, the complete counter word and pointer parameter words
are protected against actual body/transitive native writes. Original pointer
stores still require the complete source-bound ADC/address/store packet.

## Measurements and memory accounting

| Complete application | R242 renderer cycles (4,608 boards) | R243 | Fewer |
|---|---:|---:|---:|
| Original Tic | 153,707,594 | 146,906,186 | 4.425% |
| Idiomatic Tic | 154,325,918 | 147,524,510 | 4.407% |

Startup to the first actual GETIN changes 40,532→39,056 and 40,512→39,036
cycles. Each renderer sample saves exactly 1,476 cycles. These are renderer
and startup measurements, not whole-game elapsed timings. Deterministic key
replays keep their explicit ROM-stub/release environment; VICE covers actual
KERNAL/IRQ interactive behavior.

PRGs remain 7,518/7,677 bytes, mutable working allocation 260/248 bytes.
Spreadsheet remains a byte-identical 35,058-byte control. Explicit fill totals
417→420 and 466→469 bytes; reported code allocations include padding and stay
fixed. No PRG/loaded RAM, arena/capacity/frame/ZP reservation or hardware-stack
saving is claimed. Peaks remain renderer 7, startup 11, key replay 16 and
isolated helper 3 bytes. Selected byte-formal stores fall 162→18 per board;
the prior word publication already optimized by R242 stays fully ordered.
The word and byte rounds together reduce sampled renderer cycles by about
8.0% versus R241; keep each round's baseline separately in history.

## Verification and provenance

Four new unit tests cover actual complete applications/AST/types/call counts,
early/transitive effects/changed packets/unknown origins and guards, the
indexed dummy-read ordering case, and public/zero-trip/varying/observer
fallbacks. All gates and actual final compiler hash are in the frozen record.
Independent source inventory uses the real CLI loader and shared late stage;
before-byte output must equal the saved R242 ordinary assembly. An independent
whole-instruction reconstruction permits exactly the stated 12-byte insertion,
15-byte deletion and 3-byte padding. Every source function entry, full typed
formal, data/frame/table object and normalized map remains exact. Annotated
zero-byte labels independently bind/reassemble every actual JSR site/target.

Reuse the exact unmodified R242 Peddle checker binary/source, with a new
independently bound two-byte-formal plan. It compares every source entry/RTS
raw AXYP/SP and complete typed own formals, actual real calls/own PC+2 return
payloads, final data and all other ordered writes. Only the two newly hoisted
byte formals have a separate exact ordered value-change journal. Their physical
stores fall 1,749,276→194,364 over all modes, while all 47,408 value-changing
events remain equal, case by case. No parameter/CPU substitution or mask is
used. Prior word-formal stores are ordinary fully ordered writes. The same
actual JSR ordinal/high-low role comparison handles relocated return PCs;
raw hardware bytes need not be identical. Independent 162-write glyph/color
oracles cover every real Board. All 31 source functions per application are
observed over 1,492,518 pairs; original full-width/ambient-mode kernel controls
remain unchanged. Three actual wrong/missing publication/callee-clobber faults
must be rejected despite the separate journal.

Full unit/host/assembler gates, source/module/sidecar controls, one settled
two-app interactive VICE batch, and installed CLI smoke bindings are mandatory
for acceptance. All 34 original static/stack profile and first-class paired
sources are freshly recompiled and exactly bound to accepted PRG/assembly/
labels/maps; their prior 7,070/2,048 measurements are reused explicitly, not
described as fresh timings. Preserve 117 original source/ABI/arena/ZP artifacts,
103 module images/818 sidecars, the original 321-input pre-optimization history,
35 additive inputs and every historical short-count regression. The 356-input
corpus changes only the two full apps at fixed sizes; all 350 host timing rows
and 354 other images stay exact. No new competitor parity claim is made.

During development, the first positive reorder test assumed a stable numeric
table label after moving a function; source statement IDs correctly changed.
The final test instead verifies the actual guarded certificate and relative
target/table frame order. The stricter dummy-read proof was added before
acceptance; final source build, emissions and broad checks bind it explicitly.

## Next highest-impact work

Prefer measured application admission or recurrence/address transformations
over another census-only round. First compare generic finite-progression
membership strength reduction against admission work: the retained glyph helper
has five repeated equality decisions for {0,2,4,6,8}. Preserve the full u8 domain
and its actual A/NZ/C recipe (current disjunction sets C even on the false path),
and retain/report any early-match short-case regressions. No gain is claimed
until actual native measurement. Explicit private configured-static retention
could safely expose existing passes to more complete applications: retain the
actual Program/options, prove exact source/native static frames and interfaces,
and leave public/fixed/module/DLL/stack/unknown contexts guarded. Compare that
coverage and measured code traffic with residual software-stack setup and
retained-call recurrence forms. Repeated compiler argument scratch traffic is
another opportunity, but needs actual read/overwrite/final-lifetime proof;
the new formal write journal is not permission to ignore compiler scratch
writes or skip real call snapshots. Rank reusable dynamic gains and code/RAM
impact against implementation plus proof/maintenance effort.
