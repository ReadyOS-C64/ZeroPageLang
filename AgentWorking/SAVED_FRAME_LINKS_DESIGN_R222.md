# R222: source-backed unread saved-frame links

Baseline installed R221 f2656629…; main thread only, no commits/remotes. Preserve original source refactor and first-class policies. This round reduces software-stack overhead, following the user priority. No arena shrinking, calling-convention/type change, or arbitrary numeric-store DSE.

## Measured opportunity and design

Fresh actual R221 normal CLI compiles and complete protocol replays confirm one canonical link packet in each of four stack profiles. Natural/default/explicit-real-call word nested each executes it10704 times:85632 store cycles plus42816 immediate producer cycles; byte nested12275 times:98200+49100. This read-only result was a4.4–5.4% traffic ceiling; the fresh candidate below now captures it. All case instructions/cycles/input/result oracles exactly match R221. Real link readers in other candidates stay protected.

Require full original typed source caller/callee frame layouts and knownFrameOffsets. The two-byte link is exactly at callerFP+callerFrameSize, the next callee FP is link+2, and saved payload equals original callerFP. Require actual native singleton FP/SP at both original stores and actual native callee entry FP/SP, all closed control/image/hardware/source/private-arena guards. Canonical post-guard immediate/adjacent absolute store pair and straight-line original stack JSR must match. Global native read/alias exclusion must cover both bytes, including indirect/read-modify-write/numeric/indexed/unknown contexts and symbol aliases. Never discard a reader because a name looks private; unknown reads decline. All two bytes are removed as a unit; a live byte retains both. Private arena link capacity/reservations/overflow trap/parameter frames remain unchanged.

Remove only stores initially (no register/flag effects); existing complete source-aware cleanup may remove actual dead immediate producers later. Real physical JSR/RTS and raw entry/return contracts remain. Do not invent source parameter values or partially sized objects. Tests before/with implementation; Peddle and full-source/native/alias/adverse proof, fresh static/stack/explicitcall/corpus/size/memory histories, batched VICE before installation. R221 stays installed until accepted proof. Application-region effect/alias admission and broader loop/induction/reduction work remain next; do not spend multiple rounds polishing a tiny link packet.


## Accepted normal CLI results

Normal candidate `71a18ae0353f7867400c74742fea0a2e9754fcafb6e50c7d9b10499c5d305492`, built/source-bound from unchanged final sources. All30 profiles/7070 calls per compiler freshly compiled and measured:

| Profile | PRG bytes | Protocol cycles | Working bytes | HW peak |
| --- | ---:| ---:| ---:| ---:|
| Natural stack nested |359→349|2936951→2808503|13→13|8→8|
| Default stack nested |359→349|2936951→2808503|13→13|8→8|
| Byte stack nested |353→343|2715768→2568468|15→15|8→8|
| Explicit real-call stack nested |359→349|2936951→2808503|13→13|8→8|

Word profiles save128448 cycles each (4.37%); byte147300 (5.42%). Separate-image totals −40 bytes/−532644 cycles, never a global compiler/app percentage. All26 other profiles exact, including every static case and five other explicit real-call controls; all24 retained call witnesses/160 complete typed helper entries remain. No per-case regressions; zero count exact. All932 changed-profile opcode traces reproduce saved per-case cycles/instructions and prove exactly12cycles/four instructions per executed packet; taken-branch/index extras unchanged.

All354 original corpus inputs retained, four PRGs change: nested_stack−10B/576cy, stack_direct_byte_conditions−40B/72cy, stack_mixed_argument_scratch−20B/24cy, stack_to_stack_bridge−50B/60cy. Total−120B/732cy;350 exact/no regression. All four are in the original321 set: common exact-input R137 history now−6615B/112594cy. R221 linear gains, code growth and short-trip regressions remain unchanged. No new example syntax or source rewrite.

Memory allocations are unchanged: original complete parameter/local/scratch frames, two link bytes of capacity, arena bounds/traps, ZP ranges, resident work, reserved/allocated/written high-water and hardware peak. Timed arena write coverage loses the two unread link bytes. Word profiles keep17-byte written high-water and256-byte arena; byte keeps8/256. This removes write traffic, not a two-byte allocation. Link cells have no fabricated source value or debug publication.

## Behavior and admission proof

Three new tests first demonstrated the missing optimization, then passed positive/idempotence and negative source/native cases. Full1513Zig/14report/4byte/4real-call checks pass; full239 language pass/571 compile-fail/9 runtime-fail/109 smoke host cases and74 section round trips pass. An initial optional integer comparison compile error was corrected with checked full-width arithmetic. Two negative tests initially changed an FP/SP value that later native code overwrote before use; those changes were harmless to link deletion. They were replaced by genuine wrong callee-entry FP/SP witnesses. Real reader/payload/address/type/observer checks were retained, and no admission guard was weakened.

Independent original full-AST/frame/source-call certificates cover all four changed profiles and all four corpus images. Complete typed slots and source ABI call paths identify caller frame end/callee entry. Corpus proof retains mixed-context functions and requires singleton offsets only for each removed caller/callee link. Entire assembly differs only by canonical four-instruction packets; all original source publications/data allocations and every retained instruction/control line are exact. Fresh independent assembler anchors match actual ordinary CLI bytes.12 corpus packets and four profile packets admitted; remaining reader/unknown candidates retained.

372224 actual normal CLI before/after native pairs: three word rows74240 each (all65536 wordseeds atcount1,16 seed edges×all256count,32 binary status×16seed×ninecount); byte149504 (all256×256seed/sample atcount1,16×16edges×all256count,32status×16seed×four sample×ninecount). Four rotating hardware SP contexts; source D-clear, not all-state/decimal Cartesian proof. External real JSR at$3000 enters actual benchmark; original prefixes and every real helper call execute. Compare full actual AXYP/SP and software pointers at actual physical entry/call/return, every full declared parameter byte, original source publications/actual carriers, all retained operand/IO/ZP/arena/hardware events, retained frames/external RAM and live caller stack. Source-certified old link payloads/sites and exact two writes per iteration are validated, and any actual read of either removed byte rejects.

Per phase:25873408 physical source entries,52726272 complete parameter bytes and729754112 ordered actual events. Every actual relocated JSR return byte is validated and assigned its real call identity. No hardware instruction changes; there is no free-slot idle-value exemption. The only final arena byte differences allowed are the exact two source-certified unread link cells. The exact four external harness instruction bytes are independently validated against the real entry; their relocated JSR operand bytes are code, not external data. A preliminary QA memory comparison initially included those code operands and failed; fixed only that explicit harness-code boundary and reran quick/full proof. No production change or CPU/source substitution.

The four actual full-main corpus pairs additionally compare377 actual source entry/call/return CPU/software-pointer/full-parameter events, all15 original literal assertions, and native packet counts48/6/2/5 explaining every byte/cycle delta. Mixed-context parameters come from their actual runtime FP. This supplements the full profile operand/hardware journals; it does not claim a full microcycle bus journal for those four literal fixtures.

Fourteen adverse checks reject false original word types/public roots/frame sizes/observers, an unexplained deleted parameter byte/extra balanced hardware, and false actual native link addresses/payloads/sites/exemptions/parameter addresses/entry FP/execution counts. Full ordinary originals remain unchanged during native faults.54 normal-IRQ VICE cases/12steps pass across all four changed stack profiles plus natural and explicit static controls, with high-word seed and255-count edges, actual original code/data/full inputs and independent result oracles.

103 module/placement PRGs and818 sidecars are exact; all110 prior source archives unchanged. Fresh complete tic-tac-toe7677B and spreadsheet35058B code/data/assembly/labels/maps remain exact; no application runtime gain claimed. Atomic installation requires the frozen record and six exact fresh installed emissions, copying only the same already executed normal compiler. No commits/remotes/subagents; goal active.

## Next impact target

Take application coverage now, rather than polishing more small link/load packets. Inspect actual inline-asm/control/effect declines and hot paths in complete tic-tac-toe/spreadsheet. Candidates include tic-tac-toe maskFor/winner/board scans and spreadsheet math_divide, calc_walk/recalculate, expression loops and grid_draw. Establish returning-call/alias/IO/IRQ/bank/image/stack effects and region layout boundaries before reusing existing passes. Unknown effects remain fences. Kernel size/timing and whole-app initialization/render/verification must be distinguished. Broader induction/address strength reduction and reductions stay the next transformation family; no new flags/features or competitor refresh before substantial application progress.
