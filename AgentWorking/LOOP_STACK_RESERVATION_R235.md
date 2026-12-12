# R235: reserve an invariant software frame once per loop

Normal source-bound compiler `dcce3238a9fc1efc7a7af6392473234b56546fe1ad2c2cb01cf5ff7b6a95fb83`; saved R234 `4478f60f…`. Verification complete; promotion is bound separately by `build/opt-after/round235/installation.json`. Overall goal active, main thread only. Preserve dirty first-class-source migration and all historical baselines; no commits/remotes requested.

## Implementation and proof

Common benchmark overflow guards were already elided. The remaining repeated reservation/pop of the same full frame was the measured target. `src/codegen/tass64/loop_stack_reservation.zig` moves these invariant pointer stores outside a closed loop, then uses existing source-aware dead-producer cleanup. It runs last, after R234/R233. `emitBeforeLoopStackForTest` is a shared checkpoint, not a copied pipeline. Actual calls, full source formal/local/scratch cells, link capacity and overflow behavior stay. Caller SP deliberately remains at the reserved top **between** calls; every actual callee entry/RTS and enclosing caller exit retains original FP/SP. Reservation lifetime grows, not its size. No flag, source setting or narrowed helper.

Source `knownBaseFunctions` for base static callers or `knownFrameOffsets` plus complete caller/callee frame plans for stacked callers must agree with immutable actual native FP/SP at loop top/exit, every selected call/return and callee entry. Stack callers retain their two-byte parent link. All enclosed JSRs must be actual source loop calls with the same full reservation top. Unknown/joined contexts decline.

Both static `_top/_done` and stacked `_start/_end` labels work; stacked body labels use the separate condition namespace. Reject external entry, nonlocal exit, early RTS/RTI/BRK, unknown notes and SP reads/address dependencies. Independently bounded ordinary accesses must be disjoint from SP. Effective-address bounds alone cannot certify `(SP),Y`: pointer-pair fields and numeric aliases are checked separately, including `address(...)`. Only exact known named SP stores of source/native base/link/top bytes disappear. FP stores stay.

Insertion register/NZ death uses the source-aware CFG query; immediate LD/ST preserves C/V. Original producers remain until existing cleanup proves them dead, including real call/return and source publication consumers. Labels/counters stay. Inner-first nonoverlapping edits introduce no branch; retained conditional spans must be no larger or independently in signed range. Resident limits/arena separation, complete control/observer guards and all actual entry/RTS FP/SP certificates repeat on final output.

The CFG parser recognizes ONLY R227's validated four-field `zeropage_stack_compare_width owner=… lhs=1|2 rhs=2|1 high=implicit_zero` declarative note. Duplicate/unknown/register-bearing fields, other widths/high modes remain barriers. Actual instructions stay consumers. All thirty retained profiles and three additional full-source QA cases have pre-loop checkpoint assembly exactly equal to the saved normal compiler, isolating this final loop pass rather than attributing incidental earlier cleanup.

## Measured results against R234

Both normal compilers freshly rebuilt thirty retained profiles/7,070 independent-oracle cases each. Fourteen stack profiles improve; sixteen controls are exact. Default/real-call variants repeat convention coverage, not independent workloads. Complete per-case/footprint data: `build/opt-after/round235/profile-comparisons.json` and CSV.

| Distinct profile | PRG bytes before → after | Protocol cycles before → after | Fewer cycles |
|---|---:|---:|---:|
| Word branch | 310 → 310 | 1543400 → 1424970 | 7.673% |
| Word leaf | 254 → 254 | 1416967 → 1312017 | 7.407% |
| Word nested | 349 → 349 | 2808503 → 2703713 | 3.731% |
| Expression leaf | 249 → 249 | 1363335 → 1258385 | 7.698% |
| Aliased XOR | 370 → 370 | 2552428 → 2445568 | 4.187% |
| Masked leaf | 291 → 293 | 1543855 → 1460345 | 5.409% |
| Byte branch | 267 → 267 | 1476812 → 1356632 | 8.138% |
| Byte nested | 343 → 343 | 2568468 → 2448288 | 4.679% |

Retain all **255** short-case regressions: 239 zero-trip cases +10 cycles and sixteen masked one-trip cases +2. Ordinary low-byte loops break even at one iteration. Masked output grows two bytes; private raw-register/return requirements can retain a producer after its SP store disappears. Do not claim universally smaller/faster output.

Loaded mutable working storage, complete source frames, 256-byte arenas, observed write high-water, six distinct ZP bytes and timed hardware-stack peaks remain. Masked PRG/loaded image grows two bytes. Additional full-source stacked caller, cross-page base c8fd, and combined QA are explicit witnesses, not benchmark substitutions or permanent examples. Native checker includes an external JSR around main; its HW peaks are two bytes above the timed benchmark convention.

Four original first-class matched static/stack sources freshly compile/measure 2,048 cases and remain exact: additions static1049B/685056cycles, stack1063B/714912; comparisons static637B/254294, stack693B/276184. Their loops are already summarized or lack repeated stack calls. They retain full values/ABI/arena artifacts; different caller/loop lowering prevents a pure ABI-overhead claim.

356-input corpus: six changed images, net **+2 PRG bytes/−12848 host cycles**;350 images exact. All350 timing rows run freshly. ABI branch−790/leaf−630/nested−470; mixed induction−2540; selected byte loop−8150; known-base bridges−268/+2B. Original321 history remains−6526B and advances−121991→**−123881cycles** versus saved pre-optimization baseline. Thirty-five additive inputs remain separate. Idiomatic Tic7677B, by-value Tic7518B and Spreadsheet35058B are byte-identical to R234. Previous renderer/startup gains remain historical; no new full-app/competitor percentage.

## Verification and retained diagnostics

1569unit/report tests; targeted eight including imports; fullhost241language pass/571compile-fail/9runtime-fail/109smoke;74section round trips. All103module/placement PRGs,818 public/DLL/ordinal/relocation sidecars and117 original source archives/digests remain exact.

97,860 actual normal-source native pairs across fourteen changed profiles and three full-source QA configurations. Per compiler:6,859,200 source entry/RTS boundaries,23,806,760 complete physical stack-parameter bytes,3,429,600 real JSRs. Includes all65,536 word seeds at count1, all256 counts with16word seeds in four configurations, varied binary status/four caller SPs. Original main executes via real harness JSR through its real return. Raw entry/return AXYP/HWSP, initialized FP/SP and full original stack parameters match; main pre-initialization software pointers are not interpreted. Each image validates its own JSR/RTS/PHA/PLA bytes and PCs. Ordered output matches independent protocols; readonly required inputs/write domains/arena/caller canaries hold. No full private hardware-page identity, fake static RAM carrier or source/CPU substitution.

Loop cuts explicitly check oldSP=base/currentSP=top and actual current restoration=base. Seven normal-source controls retain exact PRGs: public roots, ZP/HW/arena/code observers, joined context and retained too-small-capacity guards. Exported-stack experiment retains its unsupported-bridge diagnostic. Eight altered native packet controls and strict width-note tests pass; three actual native faults (reservation/restoration/full-word high load) reject.

Final normal-IRQ VICE: six native images/54independent cases/12steps, original saved/current leaf plus stack caller/cross-page/combined/byte nested. Same-width SYS/external harness preserves all original code/data; actual main initializes pointers and returns, output words/finalFP/SP checked. Peddle supplies timings; unchanged full apps keep historical interactive evidence.

Initial const errors, incorrect unit assumptions about empty/mixed-width frames, stacked label/note declines, diagnostic-clone attempts, inventory/before-profile completion race and exported-stack rejection are retained. Transient source shims clean in finally. QA wording corrections re-ran affected measurement/binding/native metadata before freeze; production source/compiler stayed stable. Source-bound build, patch/snapshots/history/hash audit and fifteen installed emissions bind the final compiler.

## Next work by benefit/effort

Bound the next inspection to remaining repeated fixed-frame setup/producer/link traffic and hot complete-app loop/address work. Reuse all-context source/native proof. Broaden recurrences/reductions or induction/address strength reduction across actual kernels. Original by-value Tic needs per-access native copy/object/index origins before existing regional passes apply; do not waive its enclosure. Unknown Spreadsheet banking/asm stays a separate proof boundary.

Rank dynamic savings and real coverage against implementation/proof/maintenance effort. Avoid open-ended new analysis without a selected consumer. Zero-trip rotation/peeling can address measured short-trip costs only if it earns the added code/proof complexity versus larger loop/app opportunities. Refresh competitors after substantial like-for-like progress. Main thread only; goal active.
