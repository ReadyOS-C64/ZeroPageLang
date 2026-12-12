# Next optimizer work: safe application coverage and broader loops

Latest accepted normal compiler is R222 `71a18ae0353f7867400c74742fea0a2e9754fcafb6e50c7d9b10499c5d305492`; use its installation.json to confirm promotion before a new baseline. Overall goal active; main thread only. Preserve the dirty migration/refactor and all first-class memory/callconv/ZP artifacts. No commits/remotes requested. R219 accepted evidence and two documented page regressions stay in `RAM_RELOAD_AVAILABILITY_R219.md`, `optimization/round219-ram-reload-availability.json` and its installation.json; later source edits naturally invalidate historical live-source hashes, so retain archived reports/patches/binaries.

## User priority policy

Broaden recurrence and loop transformations, reduce software-stack overhead, and make existing optimizers safely usable in complete applications. Rank dynamic savings and reusable application coverage against implementation plus proof/maintenance effort. A small enabling regional proof may outrank a new specialized pass. Large isolated percentages do not establish application impact. Preserve original/prior/additive histories, full source types/values, declared ABI and public/DLL export/ordinal/relocation/bank/IRQ contracts. No unrelated language/loader features, source rewrites to manufacture wins or new optimization flags. Peddle targeted tests first; meaningful host/assembler batches and batched VICE. Main thread only, no subagents.

## R220 bounded investigation completed

See [fresh census and decisions](APPLICATION_OPPORTUNITY_CENSUS_R220.md), `optimization/round220-application-opportunities.json`. Read-only384 CLI source/artifact rows =352corpus+30profiles+two newly compiled full applications. Strict image proof151 rows;326 function occurrences with loops/eight current source recurrence forms. Counts repeat sources across profiles. Full tic-tac-toe31functions/10loopfunctions/fivescalar-pure; spreadsheet128/19/11. Both have inline asm and incomplete size CFG, so whole-image private rewrite proof fails. Scalar purity alone cannot justify pointer-loop or asm/IO/banking safety. Full application compiles establish size/metadata baselines, not application runtime results.

Exact assembler/Peddle bounded padding trials reproduce R219 page penalties:6B spreadsheet trial−52cy,2B byte-bound trial−256cy, same instructions/assertions/no newly crossing literal branches in those two images. These are experimental timings, not accepted compiler gains or full alias/observer/hardware proofs. Existing maxBytes is an upper bound, not exact ZP/absolute layout. Defer new exact-layout machinery after this bounded investigation and leave both regressions visible.

Census recognizes four still-unsummarized linear profiles (primary/default/expression/addition static leaf), state1/index1/addend33027. An initial commentary count of five was corrected to four. Existing doubling forms remain unchanged controls. R221 now summarizes those four linear profiles; software-link and application-region work are next.

## R221 accepted: linear wrapping word recurrence

Normal compiler `f2656629…` extends the existing source-proved private closed recurrence to s'=s+i+b using parity factoring before modular reduction and one bounded product. Four of 30 profiles improve 87.5–89.9% in protocol cycles with 44–50-byte growth each; all 64 count1 regressions (22–30 cycles) are explicitly retained. The other 26 profiles, including all stack and six real-call controls, are exact. New first-class literal static fixture saves 79819 cycles and two working bytes/one host hardware-stack byte, with 43 PRG bytes growth; explicit stack fixture is exact. All 352 prior corpus images and both complete applications are exact. No whole-app gain yet.

1510 Zig/full host/74 sections, 1633280 native recipe pairs, all 16777216 bias/count algebra combinations, 371200 actual normal-CLI full-source/ABI pairs, 17 negative checks, 900 opcode traces and 74 normal-IRQ VICE cases/16 steps pass. See LINEAR_WORD_RECURRENCE_DESIGN_R221.md and the frozen round221 record/installation evidence. Original/prior/additive histories and all source artifacts remain separate. No need to repeat green unchanged broad gates without a new production change.

## R222 accepted: source-backed unread saved links

Normal71a18ae… captures the measured stack traffic: natural/default/explicit-call word nested359→349B/2936951→2808503cy; byte353→343B/2715768→2568468cy (4.37–5.42%).26 other profiles exact, all7070calls per compiler fresh/no regression. Four retained corpus inputs−120B/732cy,350 exact. Arena/frame/link capacity/full parameter allocations and high-water/ZP/hardware budgets stay; only two unread link writes disappear. Original321 history now−6615B/112594cy. No new source flag/convention.

1513Zig/fullhost/74sections; eight complete original AST/whole-edit certificates;372224 native full-source pairs with25873408 actual physical entries/52726272 full parameter bytes per phase; four full-main corpus ABI traces;14 adverse checks;932 exact opcode traces;54normal-IRQ VICE cases/12steps pass.103modulePRGs/818sidecars and110 source archives unchanged; complete tic-tac-toe/spreadsheet exact. See SAVED_FRAME_LINKS_DESIGN_R222.md and frozen record/installation. No whole-app speedup claim. Take application coverage next.

## R223 verified: source integer ranges, no emitted optimization yet

Installed compiler remains R22271a18ae…. Added a readonly unsigned scalar range query over original AST control/calls and bounded for≤255. Actual tic-tac-toe cellOffset214..542 feeds pixelOffset≤624; unconstrained word inputs stay full.1184000 actual complete-app helper calls and4124304 independent abstract ring checks validate the selected facts/operators.1523Zig plus full ordinary equivalence/host checks; no target speed/size change or promotion. Source/native alias/IO/IRQ/layout/image guards remain. Scalar range facts alone are never application admission.

Existing character lowering differs across static/stack paths (e.g'A'1/65). The query now encloses both, backed by16 real controls; no behavior normalization is included. Keep this pending correctness issue separate before using any single-valued char fact. See APPLICATION_RANGE_DESIGN_R223.md and its frozen checkpoint for exact scope, diagnostics and hypotheses.

## Queued higher-impact work

Software stack: R220 finds27 potential guard/link-store packets in13rows (four profiles/nine corpus). Nominal two-store saving6B/eightcycles, with two dead producers10B/twelvecycles; hypotheses only. Some have direct/indirect consumers. Certify original source knownFrameOffsets, actual incoming/callee FP and complete link identity/alias/read/observer boundaries; retain params/frame allocations/capacity/traps/real calls/raw ABI. Never delete arbitrary numeric arena stores or partially typed parameters.

Applications: census guard declines and hot pointer/array/struct loops in complete tic-tac-toe/spreadsheet paths. Develop regional effect/alias/code/stack-observer proofs with actual consumers; do not globally drop asm/image guards. Extend recurrences/reductions, induction/address strength reduction and invariants beyond narrow scalar shapes. Separate whole-app versus kernel timing and initialization/verification overhead. Refresh competitors only after a substantial like-for-like bundle.

Next smallest testable increment: implement a readonly per-access pointer origin/effect summary using the new scalar facts and complete original source call contexts. Start with tic-tac-toe's literal screen/color pointers and drawCell offset; include original owned Board/Game objects and field sizes, structural loop/table bounds, and branch refinements such as applyMove's valid flag derived from index>=9. Cover all writers/aliases before treating scalar/object facts as stable. Unknown public pointers, escapes/integerized addresses, wrap, opaque effects, conflicting/recursive contexts remain unknown. A query returning a range does not prove native alias or ABI safety.

Reuse a shared scalar expression query with explicit proven bindings as needed; do not synthesize narrowed functions/parameters or duplicate pipelines. Actual source/physical argument objects and policies remain. Do not select one context or discard unknown asm to make the app fit. Record every remaining decline and compare source/native access spans against real ordinary app emissions.

Keep applyMove's game.moves[game.move_count] and recordSnapshot history indexing explicitly unknown until a reachable-state count bound is proved. Runtime indexes are documented unchecked: array types and intended game rules alone are not proofs. Do not rewrite the app to add optimizer-friendly bounds checks.

Next native contract: preserve and audit tic-tac-toe's two actual fixed-IO asm wrappers, returning GETIN fences/vector/IRQ assumptions and generated clearScreen padding capsule. Retain exact instructions/events, bounded layouts and roots. Only a complete source/native/image/control/alias/effect certificate may be handed to selected existing optimizers through shared implementations; default guards stay conservative. Unknown spreadsheet bank/IO/70asm cases are not implicitly admitted.

Measure source kernels in the actual full applications and whole-app startup/input/render separately, then Peddle behavior/perf and meaningful batched VICE when real outputs change. Broader induction/address strength reduction/reductions remain the next transformation family. Fresh complete-app baselines remain7677B/35058B; original321history−6615B/112594cy is prior gains only. Competitor refresh follows substantial like-for-like/application progress. Main thread only; no commits/remotes; goal stays active.
