# R212: source-proved word recurrences and private orphan pruning

Production source is integrated; final bundle audit/install status is in `NEXT_FEATURE_PLAN.md`. R211 baseline is `45a186ea…`. Main thread only; existing first-class source artifacts and original benchmark inputs remain intact. No commits/remotes.

## Measured changes against R211

All24 profiles are retained; two change,22 have exact PRG/assembly/labels/normalized maps. Each changed profile has225 fresh production Peddle calls. These are specific eligible workloads, not a compiler-wide speedup claim.

| Source-policy profile | PRG bytes | Protocol cycles | Working RAM | Additional hardware peak |
|---|---:|---:|---:|---:|
| Primary static nested |239→263|1475293→74211|15→13|4→4|
| Default-entry static nested |255→249|1921261→70611|19→13|6→4|

Aggregate cycles improve95.0% and96.3%. The primary pays24 extra loaded PRG bytes; default saves6. No new ZP/software-stack allocation or policy is introduced. The resident-image growth ceiling is32 bytes. No change to the existing345-image corpus; the original321-image R137 history stays−6127B/−105128cycles. Do not add corpus and separate calling-profile totals together.

All450 per-case deltas are retained in `profile-per-case-tradeoffs.json`. Count0 is exact.16 primary count1 cases cost12cycles more; default has no regressions. Primary seed0/count255 changes34470→309cycles, count15 changes2183→557 and count16 changes2317→307. These costs remain visible.

Three durable fast host fixtures use repeated volatile RAM inputs and first-class declarations: `closed_affine_recurrence_static.zp64`, `_stack.zp64`, `_scalars.zp64`. Nine repeated calls include count0/1/2/15/16/17/255 and wrapping word seeds. Paired R211/production native results:

| Fixture policy | PRG bytes | Host cycles |
|---|---:|---:|
| Static |987→947|77919→2817|
| Stack with declared arena |1413→1413|143773→143773|
| KERNAL scalar zero-page profile |1308→1308|94646→94646|

Stack/scalar controls stay exact. Full raw CPU/SP at the host pass boundary agrees; scalar lifecycle has an active two-byte saved context at that boundary. The full host suite checks its lifecycle separately. No competitor comparison was refreshed this round.

## Source analysis and machine recipe

`loop_recurrence.zig` interprets original explicitly typed u16 arithmetic through bounded acyclic pure private static helper closures. It never mutates the AST, widths, mutability or source policies. Forms are `s'=m*s+a*i+b` modulo65536. The owner is private/unconfigured, takes u16 seed/u8 count, initializes mutable u16 state/index0, loops while index<count, assigns state then increments index1 and returns state. Helpers admit ordered explicit-word declarations/mutable assignments and final return. Unknown effects, pointers, masks/narrowing, nonlinear products, parameter mutation, recursion, configured/public/stack helper interfaces and external dependencies decline. Depth/helper/work caps prevent expansion blowups.

The machine pass currently lowers m2 and a=`2^k+1`,1≤k≤7:

`s[n] = 2^n*(seed+a+b) − a*n − (a+b) mod65536`.

For n≥16 the shifted word vanishes; smaller positive counts shift resident state. Constant-factor byte arithmetic avoids generic multiply runtime. The final count phi preserves actual A=count and X=0 across both shift paths, saving6 bytes relative to the earlier113-byte result-Y recipe. Product high stays in X. Original count/state/index allocations remain; final state/index are restored. The original header and zero path remain; entered loops restore original V0/C1, then unchanged post-loop loads restore AX/NZ.

Y is either proved to be final result low from original TYA/private unique-RTS return, or proved untouched throughout the old transitive native computation. In the latter case incoming Y temporarily occupies original index high and is restored with index high0 before final source values become available.

Intermediate private computation values are explicitly unavailable during the replacement and available from actual RAM at its end. No old private helper publications or snapshots are invented, and CPU inputs never come from shadows. New metadata is a fail-closed boundary for existing CFG/source liveness; durable tests pin that behavior.

The last pipeline pass requires complete canonical typed allocations; exact initialization/header/tail/return shapes; private ordinary owned RAM; closed native calls/branches; no foreign entries/interior-label addresses; and complete retained physical/value/alias reference closure. Bounded balanced PHA/PLA spills are admitted only with CFG-consistent depths. Other stack/status/mode operations decline. Both original/final whole-image and hardware-stack observer checks, branch/layout bounds and source image limits must pass. Explicit SED declines; verification is the binary source domain, not arbitrary decimal-mode equivalence. Module/loader/placement/public/configured/stack domains remain protected rather than partially rewritten.

`private_function_pruning.zig` removes orphan private CODE only when no retained native/address/data reference names any interior label. Roots and fallthrough safety remain. Orphan chains prune iteratively; mutually referring unreachable cycles may remain. Generic pruning retains frames. Recurrence-only frame reclamation separately proves all physical labels against original full typed slots and removes only a closed orphan helper FRAME group without retained consumers. Source declarations remain.

## Independent verification and history

* Independent C++ ring arithmetic:1,644,167,168 seed/count cases across98 coefficient families. This proves equations, not native code/ABI.
* Original complete-CLI AST/full frame inventories plus separate Python ring interpretation and whole-emission certificates:37 cases, covering2 original profiles and35 factor/bias families. No compiler summary/eligibility facts are imported. Every retained nonblank line is exact; edits are confined to the loop and certified private helper CODE/FRAME sections. Independent64tass line/section anchors reproduce actual image bytes.
* Direct native static ABI:348160 paired calls across5 representative shapes; all65536 seeds/count1 plus16 boundary seeds/all256 counts. Actual original state/index checked every original iteration; exact raw AXYP/SP at first header, return-load boundary and RTS. Retained typed sections, external RAM and live caller stack compare. Only separately certified unobservable helper bytes/dead stack scratch can differ.
* Actual operand reads/writes are bound to instruction/address; NMOS branch-page dummy reads and RTS pre-increment return prefetches are explicit. Every actual private JSR/RTS return address/SP and PHA/PLA value is checked. Peddle PLA's direct-memory callback limitation is checked at instruction boundaries. No blanket journal suppression.
*35 generated families pass630 native repeated-call assertions; new durable fixtures add54 paired assertions.13 independent adverse source/certificate/native mutations reject.7 summary/5 pruning/5 machine guard tests are durable.
*26 paired actual opcode/page/region traces reproduce saved edge/interior timings; all450 deltas are retained. All measured cycle changes occur inside loop/private helper regions, with retained-instruction cycle cost exact.
*1456 Zig tests,14 report and4 protocol tests; prototype and production host233 language-pass/571 compile-fail/9 runtime-fail/109 smoke cases;74 section fixtures;21 batched normal-IRQ VICE oracle cases across static/static-default/stack,6 monitor steps.
*407 exact prototype/production profile/family/corpus emissions plus final-binary corpus bindings;103 module/placement PRGs and818 sidecars exact;98 unchanged source/refactor archives retained. Final test-only/debug-line edits are followed by fresh complete-CLI byte/assembly/map bindings before transferring already executed host timings.

Earlier exact/staged prototypes and separate code-pruning/frame-reclamation/count-phi evidence remain under `build/opt-after/round212/`. Only the final production metrics above describe the installed candidate; earlier271/261-byte and unchanged-RAM prototypes are historical intermediates.

Pinned Oscar64 `InterCode.cpp` inner/single-block loop analysis informed loop-carried values, alias/volatile/call effects and unobservable stores. Pinned Prog8 optimizer/6502 loop classes remain references. No reference implementation was copied and no claim is made that Prog8 uses this exact closed form.

Next: inspect resolved stack argument/frame-state packets and repeated offsets using the11-profile stack census. Existing passes already resolve these arenas to absolute RAM, so an indirect-load count of zero is expected. Preserve raw public call ABI, real frame/capacity/overflow/link behavior, recursive/mixed controls and first-class source pools. Additive recurrences and module/public-root pruning remain follow-ups with their own proofs.
