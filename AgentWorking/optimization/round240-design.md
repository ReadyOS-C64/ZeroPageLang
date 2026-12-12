# R240: summarize a pure loop prefix across a real stack call

The late `stack_recurrence_prefix` consumer shares the existing closed wrapping-word arithmetic recipe. It summarizes the first `count-1` iterations of a source-proved private `state'=state+i+b` recurrence, then executes the original last argument staging, complete real stack leaf call and original latch. Original source declarations, full u16 parameters, locals, complete frame capacity and static JSR sites remain. Dynamic private call count changes; this is an algorithmic loop optimization, not a per-call ABI overhead improvement. The original static/stack addition and comparison example pairs remain valid controls and are not rewritten.

## Admission and machine state

`loop_recurrence.analyzeRetainedCalls` supplies algebra under retained private explicit ABI policy. The ordinary query remains strict. Public/exported, module/DLL, fixed-placement, unknown observer and unsupported source cases retain the old lowering. The first native consumer requires a static caller, one real private stack leaf, complete known FP/SP/frame/capacity, no leaf writes or hardware-stack effects, and actual reads only from complete freshly staged formals. Forward must-definition intersections prove every formal byte and the call itself dominate all body exits. Source count/index/state are separate owned 1/2/2-byte objects; the original native initializer, header, body, latch and all entry/address references are checked. Unknown instructions/notes/Y effects and unproved paths decline.

Zero count follows the original exit. Counts1..3 retain every original call. Larger counts run a balanced PHP/PLA test and retain the original loop if decimal mode is set. In binary mode, temporarily decrement the private resident count, reuse the established linear recipe, restore count and the original last-iteration Y/V, then re-enter an identical condition before the original final full call. The summary lives after the existing RTS in the same code section. New labels have a separate namespace; original labels/counters remain. Bounded growth, branch span, image/arena separation, whole-image observer guards and an independent final FP/SP proof at every original source entry/RTS are required.

The private count/state/index and skipped intermediate frame writes are unavailable during the summary. They have no source/native observer under the whole-image certificate. Do not claim identical intermediate journals or fabricate snapshots. At the retained final logical leaf call, raw AXYP/HWSP/FP/SP and all physical formal bytes match the original last call. All other source boundaries remain in order; final mapped data, physical software arena, zero page, other RAM and the whole hardware-stack page match. Own JSR return bytes are independently checked against actual PC/SP, with comparison normalization only for corresponding static call-site return roles. PHA/PHP payloads and popped values remain raw. No CPU substitution or arbitrary register/formal masking.

## Measured impact against saved R239

| Retained full source profile | PRG bytes | Protocol cycles,225 cases | Fewer cycles |
| --- | ---: | ---: | ---: |
| Natural stack leaf |254→384|1,312,017→131,889|89.9476%|
| Stack-default leaf |254→384|1,312,017→131,889|89.9476%|
| Expression stack leaf |249→379|1,258,385→130,588|89.6226%|
| Explicit real-call stack leaf |254→384|1,312,017→131,889|89.9476%|

These are130-byte loaded-code growths, with no padding or RAM saving. All four retain13 resident working bytes,256-byte declared arena,4-byte written arena high-water and6 distinct zero-page bytes. Timed benchmark hardware peak stays6 bytes; full source main native peak stays8. Each protocol row retains48 short-count regressions of9cycles (192 sampled regressions total). Extended native tests retain every positive delta, including the decimal fallback's30-cycle gate cost. Binary count0 is exact; counts4/5 in the primary whole-source test save156/301cycles. Broad input grids are proof workloads, not representative application-speed aggregates.

The retained mixed-induction host fixture also improves29308→1342cycles (95.421% fewer), with271→401B code growth and its original custom zero page/page-crossing arena retained. The other355 corpus inputs are exact. The original321-input history remains−6654B/−124290host cycles against its saved original baseline. This improved fixture belongs to the35 additive sources, kept separate.

The other26 profile targets are exact. The original first-class static/stack affine pair remains1049/1023B and685056/702112 protocol cycles; comparison pair637/669B and254294/268504. Full applications remain byte-exact R239: original Tic7518B, idiomatic Tic7677B and Spreadsheet35058B. No new whole-application timing gain is claimed. Preserve R235's255 historical short-trip regressions and earlier sizes alongside this round's new regressions.

## Verification and provenance

The frozen round record is authoritative for completion. Final normal compiler `907cb87406851f251e4effb2cd322e9af0e90ca04984f02e595ab6c7e4d9dc13` includes an extra source-entry/RTS FP/SP reproof compared with prototype `395f473c…`; this is a production guard, not a test-only difference. All34 measured prototype target images, labels and section maps independently match final normal CLI emissions. Full host/corpus/apps and the retained four example pairs use the final compiler directly. Prototype execution hashes stay in original reports.

The independent native verifier passes200208 whole-source pairs: original oracle inputs under four raw status/HWSP contexts, all64 N/V/D/I/Z/C combinations over word/count edges for all four changed profiles, all256counts×16word seeds and all65536word seeds at active count4 and5 for the primary source. It records10666080→4998336 source boundaries,39060576→16389600 full formal-byte observations and5333040→2499168 real JSRs. Boundaries align by last logical call only under the prefix proof. Decimal cases must retain all original calls and match their saved original behavior. Binary cases also pass the independent integer oracle.

The old shared all-iterations real-call verifier is unchanged. Its original rejection is retained because it correctly found the new first actual call carries the old last iteration's parameters. The transformed row requires the dedicated native proof; unchanged rows still require the original verifier. Seven actual CLI observer fallbacks remain byte-exact; four corruptions of decimal mask, status pull, count restoration and full formal-high store are rejected. Accepted output paths are never reused for fault runs.

1588 unit tests, the full language/host batch,74 section/assembler checks, source/frame/normal-CLI binding, original/prior/additive corpus and module/source-archive controls are required. One settled normal-IRQ VICE batch passes72 cases/eight steps across saved/current natural and expression images, including zero/short/active/max counts and decimal fallback. Only the same-width BASIC SYS changes for the external harness; original native code/data bytes remain exact.

## Next work by expected benefit and proof effort

This captures a large remaining software-stack loop gap using shared arithmetic and existing source/native proofs. It does not establish competitor parity or application improvement. Next prefer a bounded consumer of existing regional facts for application address/row induction, reductions or loop invariants with actual measured dynamic traffic. Compare that with extending retained-prefix recurrence to doubling/nested helpers: those need complete last-iteration local/frame reconstruction and may cost more proof than the application consumer. Do not weaken whole-image/public/module/IRQ/alias guards, narrow sources, introduce flags, or repeat a census without choosing an implementation. Continue Peddle first and a single settled VICE batch. Goal remains active, main thread only; no git mutations.
