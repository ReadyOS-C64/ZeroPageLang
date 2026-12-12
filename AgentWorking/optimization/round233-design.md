# R233: bounded selector additions in complete applications

This increment follows the user's priorities of broadening loop/recurrence work, reducing software-stack costs and safely applying optimization to complete applications, ranked by measured benefit for implementation/proof effort. It takes the concrete remaining `pixelOffset` consumer after R232's stack reduction. No new language feature, optimizer flag, narrowed source, alternate example or competitor comparison is introduced. Main thread only; no commits.

The actual original renderer uses two conditional word additions of40 followed by membership tests selecting +1/+2. It does not multiply by40. Both complete tic-tac-toe sources remain byte-for-byte unchanged, including their distinct original Board-pointer/by-value APIs and full `u16` base/`u8` pixel parameters.

## Transform and admission

`src/codegen/tass64/selector_word_add.zig` runs at the end of the normal shared pipeline, after R228's application RAM availability pass and R232's stack pass. It recognizes a structural private default-static leaf: initial word copy; zero to eight byte-threshold conditional word additions; a terminal chain of two to eight OR-of-equality membership groups adding positive byte literals to that word; and immediate word return. Keys are unique, ascending per group, below32; the final original comparison must be the largest key. Sparse holes and every other selector retain no-add behavior. Zero increments, word selectors, additional effects/default bodies and unsupported shapes decline.

Every original native instruction, branch target, join, initializer and add packet must match the original AST. The initializer and unchanged prefix establish X=state.high on all paths. Complete disjoint original base/selector/local cells must resolve in the same ordinary owned static frame. All original local labels have unique definitions, no external interior entries/addresses, and no leaf call/trap. An existing introduced namespace declines instead of colliding.

The whole original application passes the existing R228 `boundedLeafIndexBytes` query. Original native immediate/indexed origins are resolved to whole containing frames and enlarged by the full all-context624×2 byte enclosure plus a preceding255-byte NMOS dummy-read page. They must avoid the complete changed leaf interval. This includes forwarded original Game/Board objects, rather than guessed array bounds. Explicit modules/exports/configured ABI/stack/placements/ZP policies, unknown origin/observer/assembly/IRQ/banking cases retain old emission. No global guard is weakened.

For the original apps, the terminal comparisons become a guarded9-byte table `[0,1,2,0,1,2,0,1,2]`. The `CMP #9` upper edge prevents out-of-table reads for every selector9..255. X indexes the table; a hole restores the original word high into X. A selected increment adds the low state byte, spills exactly the same low result with PHA, adds carry to the original high byte and restores/stores the original full result. Y is untouched. Prefix word additions remain exact.

The old final CMP8 default carry is equivalent to CMP9 at holes0/3/6 and on9..255. On selected cases the two ADCs reproduce the original carry/overflow, including decimal-mode native checks. Final LDA restores N/Z; all other raw bits stay. PHA/PLA counts/payloads, SP, all source stores and call/return bytes stay exact. The new ordinary readonly reads differ: there is no claim of full bus read journal equality.

## Size and memory accounting

The terminal replacement removes51 live instruction bytes per app. Nine become readonly table data and42 become unreachable padding; the prior30-byte R228 padding is retained. The table sits after the new code end, within the old certified extent, with explicit `kind=rodata` metadata. Its actual guard0..8/address/dummy-read bounds are checked separately from original source origins. Do not reject it as a newly discovered *original* alias, or relax the shared original-origin proof.

Every original function entry, caller JSR/return address, complete formal/local frame and following byte remains at the old address. Interior debugging anchors retain their names and coalesce at the merge; no source label counter changes. Pixel code/readonly section endpoints change, so complete section-map identity would be false. Maps include unreachable inter-section padding in the readonly span; the actual table has9 bytes, not81.

| Complete app | PRG | Loaded | Loaded mutable storage | Software arena |
|---|---:|---:|---:|---:|
| Idiomatic Board pointer |7677→7677|7675→7675|248→248|0→0|
| Original Board by value |7518→7518|7516→7516|260→260|0→0|

Source working/ZP reservations and ordered physical stack writes are unchanged. The measured idiomatic renderer additional hardware peak stays7. This is a speed optimization with fixed extent, not a PRG/RAM saving.

## Measurements and tradeoffs

Actual original full idiomatic `drawBoard`, same4608cases, all original callers:187030001→182799857 body cycles, **2.261746% fewer**. Each case saves918cycles; no renderer regression. Each phase executes41472drawCell/373248pixel calls,746496 independent ordered visible-write assertions and2668032 physical parameter byte checks. Entry through RTS excludes12 external harness cycles. Full invalid Cell-byte/cursor grids and all owned pointer/word slots stay. Saved R228 per-case baseline reproduces exactly.

Actual complete main startup through first GETIN entry,32 binary status contexts per original app, no CPU/source substitution: idiomatic47148→46230cycles (**1.947060% fewer**); by-value47235→46245 (**2.095903% fewer**). These exclude the external JSR6cycles. They measure initialization plus first render, not all interactive application execution.

Retain the per-selector tradeoff. Actual pixel entry through RTS over original full native images:

| Selector | Before | Idiomatic after | By-value after |
|---|---:|---:|---:|
|0|86|69|69|
|1|91|95|94|
|2|108|95|94|
|3|116|100|99|
|4|126|125|124|
|5|143|125|124|
|6|146|130|129|
|7|159|155|154|
|8|176|155|154|
|9..255|146|117|117|

The first membership match regresses4/3cycles. The one-cycle layout difference is measured, not a different source arithmetic/ABI claim. Full256-selector curves/min/max/sample counts are retained in `build/opt-after/round233/kernel-cycles-*.csv`; each sampled word/status/SP context agrees per selector. The isolated QA's accumulated cycles/regression counts are not an application percentage.

Both original matched static/stack benchmark pairs remain controls: additions static1049B/685056cycles, stack1063B/714912; comparison static637B/254294, stack693B/276184. Keep their original/full previous-round histories, software arena256B/frame9,9,11B/high-water7B for additions stack, loaded working2B/static29B, HW4/ZP6vs2 separate. Distinct exit/caller lowering means their gap is not pure calling overhead. No new competitor percentage is claimed.

## Verification and evidence

Round directory: `build/opt-after/round233/`. `binding-proof.json` binds the exact unchanged full AST/types/options/arrays, actual original normal CLI code, current shared rewrite and current normal output. Independent native layout/origin/table/frame/changed-byte checks cover both apps. No invented AST/query or narrowed function is used.

`native-proof.json` contains1376288 isolated-leaf/main pairs per app: all65536word bases×17selector edges plus16word edges×all256selectors×64binary/decimal raw-status contexts, then32 actual complete main startups. Full AXYP/SP/PC, additional HW peak/full hardware page, all ordered source/HW writes and IO reads match. Every physical JSR/RTS return slot/SP is checked; writes to code/execution outside per-phase code decline. Binary results also have an independent full-word source oracle. The leaf input injection is explicitly an additional isolated ABI proof, not a claim that those contexts come from original full main. Renderer and full main/VICE supply the actual source caller proofs.

Three new unit tests cover both original applications, a differently named structural fixture, nine source fallback variants and eight actual native corruption/entry/alias controls. Initial unit failures were test-only: a trailing newline equality and a malformed inline-asm fixture closing line. The valid Zig-shaped fixture now has separate closing lines; no parser relaxation. A provisional normal compiler hash became stale after fixing that test. Final evidence is regenerated/bound to the settled source compiler; the source-hash gate correctly rejected stale benchmark work. Initial logs remain diagnostic history, not accepted production results.

Final full-unit/host/corpus/profile/section/normal-IRQ VICE/frozen/install status is recorded in the frozen round233 record and installation evidence. All prior/additive baselines remain immutable. Overall optimization goal remains active.

## Next work

Broaden this actual consumer only when a source/native observer and caller contract proof supports it. Row additions are now the repeated remaining work: a full offset lookup or induction/address reuse could remove more, but merging two word additions changes intermediate source/HW writes and potentially final carry/overflow. Do not silently drop the current strong endpoint proof or call those states dead merely because a benchmark does not read them. Measure the actual drawCell loop/caller consumers and choose a reusable regional effect/liveness certificate or broader recurrence by benefit versus proof effort. Unknown full-context relative FP and frame reclamation remain separate stack targets; preserve capacity and original ABI examples.
