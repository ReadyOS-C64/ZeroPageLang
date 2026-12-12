# R252: forward private native spills into their existing local slots

Checked ReleaseSafe compiler `b7da5bcc7fd08e390a789cae315e4affdae217bb098b11c14a9ba7f46e25c5d9`; saved accepted R251 baseline `422350ee890b327388c853192d677039050f865777a0a402b248f4446d66ee73`. The broad optimization goal remains active, main thread only. This increment reduces repeated hardware-stack traffic in complete application loops; it does not reduce general software-stack call costs or establish competitor parity.

## Behavior and proof

Generated word arithmetic sometimes saves a byte with PHA, calculates the other byte, restores the saved byte with PLA and immediately writes it to an ordinary local slot. The shared rewrite moves that exact existing STA to the PHA site and removes PLA plus the old STA. The intervening computation executes unchanged. Three packets in each application's `pixelOffset` helper qualify, including a packet that reads the disjoint high byte of the same local word.

Admission requires the original complete AST/options, existing regional source/native/control/physical observer certificate, a private non-root native leaf, owned ordinary static storage and canonical exact-width instructions. Every crossed instruction remains in one straight-line packet: no labels, source notes, callbacks/calls, branches, writes, SP operations, mode changes, numeric/indexed/indirect memory or unknown instructions. Direct ordinary reads must be proved disjoint from the moved store. Existing source-aware liveness must prove A/N/Z dead after the old store on every path; C/V/X/Y/D/I and final SP remain exact, including NMOS decimal arithmetic. A moved store retains the original PHA's A consumption, and deleted PLAs cannot supply kill witnesses to earlier edits. No arithmetic is reassociated.

One liveness path initially stopped at `zeropage_selector_word_add` metadata. The consumer now projects only the exact selector producer notes already certified by the existing immutable source/native table-and-guard proof as non-value notes. Actual native text and source-value events remain. Unknown or malformed notes still decline. This shared certificate unlocks the third packet without globally weakening note handling. Initial two-pair expectation failure and diagnostic logs remain under round252.

The leaf restriction and exact tail fill keep every actual JSR PC, original function entry, source frame, table and following allocation fixed. Interior helper labels move consistently; branch spans are rechecked by the regional consumer. A separate actual NMOS-byte decoder/reassembler independently finds all three packets, checks interior entry absence, moves exact original STA bytes, remaps every native branch/JMP, restores six zero tail bytes and reconstructs the **entire final PRG**. Full normalized maps remain identical. The former private glyph helper still exists; no public/module/DLL root, interface or layout is removed.

## Measured results versus R251

Fresh normal CLI images and unchanged original sources are executed by pinned Peddle. Both complete applications retain their original full domains and actual helper entries.

| Scope | Original application | Idiomatic application |
| --- | --- | --- |
| Complete renderer,4608cases |133408346→129053786 cycles, **3.2641% fewer** |134713742→130359182, **3.2325% fewer** |
| Cycles saved per board |945 in every measured case |945 in every measured case |
| Existing54legal Cell/cursor sample subset |1554300→1503270 |1568394→1517364 |
| Startup to GETIN, cycles per case over32status cases |36557→35612 |36534→35589 |
|272key/release replays, explicit GETIN ROM stub |28602539→27885284 |28590840→27873585 |
|741347wide helper cases/app |62742675→56341651 |62836578→56435554 |
| Loaded PRG bytes |7518→7518 |7677→7677 |
| Mutable working bytes |260→260 |248→248 |
| Explicit tail fill |379→385B |428→434B |

No current sampled timing regression. The legal sample subset is already inside the4608case renderer cohort, not additional measurements or all legal states. Key replay timing is not real-C64 elapsed gameplay. The helper aggregate includes all65536base words with four selectors, all256selectors at sixteen word edges under64status combinations (including decimal), full256Cell/256pixel glyph domains and the original other helper tests; it is not a representative whole-application speedup.

Actual additional hardware-stack peaks fall7→6 in rendering,11→10 in startup and3→2 in the helper cohort; key replays stay16→16. The C64 hardware-stack page reservation remains256bytes. Software-stack reservations/high-water, zero-page claims, arenas and loaded/mutable allocations do not decrease. Six live instruction bytes become equal tail fill; this is not loaded-size saving.

## Execution correspondence and verification

1492518fresh actual native before/after pairs pass. Both sides already contain the R251 glyph clone:7104448actual physical-or-inline source cuts and21219456full typed parameter bytes per phase compare raw AXYP/SP/full formals. There are5355172physical cuts,874638actual inline entries and equal2683620real JSRs per phase;5367240actual return-payload bytes per phase are independently validated against each actual PC+2/SP. No source/CPU state is fabricated.

3286594actual old PHA/PLA pairs disappear. Actual full pre-CPU/SP and prior destination byte compare at each old PHA/new moved STA. Old push, old pop value/SP and old late store are validated independently. Every remaining raw hardware write and every ordered ordinary write stays equal. Actual glyph-formal reads and all selected pixel formal/local reads compare; final ordinary RAM, independent boards, outer CPU and actual own returns agree. Only the specifically byte-bound old PHA writes are omitted from a comparison-only hardware shadow, which never supplies CPU reads. Any final raw hardware difference requires the exact removed old write as its last producer. Hardware high-water is measured independently on each side.

Three real altered-PRG faults are rejected: a wrong moved-store destination; SEC before a real RTS (equal ordinary writes/data, wrong actual CPU/source return flags); and an extra balanced PHA/PLA/RTS (equal ordinary data/raw CPU/source ABI, extra actual hardware writes and peak). These are fault witnesses, excluded from normal timing counts. Unit negatives retain live A/N/Z, aliases, SP observers, memory effects, mode changes, alternate entries, notes, widths and unknowns.

All1640unit/report tests,12targeted Debug tests (including five range tests and three import wrappers), full host241language passes/571compile failures/9runtime failures/109smokes with350exact target metrics,74assembler section fixtures and one settled46step two-app interactive normal-IRQ/KERNAL VICE batch pass. All31original source functions per app remain instrumented and observed through the combined cohorts.

All34fresh static/stack benchmark/profile and original matched ABI/arena example emissions retain exact R251 PRG/ASM/labels/full maps. Their accepted7070profile and2048paired timing cases/footprints and regressions are reused explicitly by image identity: zero fresh timings for unchanged controls. Both source calling conventions remain in every analysis. The original affine pair remains1049/1023B and685056/702112cycles (static/stack); comparison pair637/669B and254294/268504cycles. R247/R248 retained-prefix gains, short-count/decimal costs and all earlier regressions remain separate.

356exact corpus inputs retain354PRGs/all350host timings; only the two complete app images change at fixed size.117original source archives,103module PRGs/818sidecars and source ABI/arena/dependency identities stay exact. The original321input history remains−6654PRGbytes/−124290host cycles;35additive inputs remain separate. These sums do not include renderer cycle savings in the host timing column.

## Selection decision and continuation

The preliminary native-range/aligned-packing experiment passed its own tests and explicitly rewritten assembly saved16loaded bytes per app. Its layout change also admitted51B of idiomatic key-handler cleanup into padding. Both were left **unaccepted**: the expected gain did not justify continuing a placement/observation campaign ahead of loop work. Exact experimental source is preserved in `build/opt-after/round252/packing-experiment-source/`; production storage/physical layout was restored to hash-matched R251 sources. Neither16B nor the key-handler cleanup contributes to this round's results. Native byte-range analysis and its five tests remain reusable infrastructure, without a claimed optimization gain of their own.

The immediate next target stays broader loop/recurrence/address transformations or residual genuine software-stack protocol traffic, selected from current emitted costs and reusable proof coverage versus implementation/verification/maintenance effort. Avoid extending small spill/return-tail whitelists merely because their gates are now convenient. Oscar64/Prog8/LLVM-MOS are technique references; refresh like-for-like comparisons after a substantial bundle. No git mutations or subagents.
