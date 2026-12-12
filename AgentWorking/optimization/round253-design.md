# R253: reuse actual register values for software-stack frame reads

Verified checked ReleaseSafe candidate `c8bed47e1419d0b85bff524880e57dad78654c032f1b3fa1627553f2e892d32c`, prior accepted R252 `b7da5bcc…`. Main thread only, broad optimization goal active. This is a small shared calling-path improvement, not a new recurrence summary, calling convention or application speedup.

The private-stack availability proof now recognizes a real STA/STX/STY as well as a load as evidence that A/X/Y equals a specific actual arena byte. It meets every CFG predecessor, rejects unrooted/backward edges, aliases, source-register changes, calls, hardware-stack effects, unknown effects and missing producers. Numeric frame accesses join already-certified indirect accesses; forced-byte encodings decline rather than acquire false absolute-address facts. All original private source/layout/observer, exact pointer and complete call-context proofs remain mandatory. No array lengths, startup zero values or incoming registers are assumed.

A repeated LDA can disappear if A already holds the byte and N/Z are dead. If N/Z are live, ORA #0 refreshes the exact original A/N/Z while preserving every other register/flag/SP, including decimal mode. Otherwise a proved X/Y value supplies TXA/TYA with the original load's exact result and flags. Later retained flag definitions remain in liveness; deleted loads cannot silently define flags. Real stores, full source parameter widths, actual calls, FP/SP publication and capacity/overflow behavior remain.

The existing early consumer shares these facts, and one bounded final consumer runs after frame/loop lowering. Earlier placement hid A behind soon-to-be-removed setup; it saved only2B/2cycles in nested profiles. Final placement removes the low reload and forwards high X in the actual nested-call handoff:

```asm
; before                       ; after
lda $c806                      sta $c80d
sta $c80d                      txa
lda $c807                      sta $c80e
sta $c80e
```

All arithmetic, formal stores and real calls remain. This saves5loaded bytes and6cycles per executed handoff. Independent full-old-assembly substitution/reassembly reconstructs each ENTIRE final PRG, checks all data object sizes/labels, and independently binds every actual JSR PC/opcode/target on both images. Original AST/types/options/frame plans are freshly loaded through the real CLI and remain unchanged; the shared final pipeline equals actual normal CLI output.

## Results versus R252

All30original profiles were freshly compiled/measured on the same7070runtime cases per compiler. The three nested-stack contexts (default stack, explicitly configured stack, explicit helper-stack calls) each improve499→494PRGbytes and151484→149942cycles over225cases, **1.0179% fewer**. Their machine images match each other, but their source-policy/ABI contexts are retained and tested separately. There are no sampled regressions; count0 saves nothing, short paths save6cycles per actual nested call and already summarized paths save6cycles at the retained call. Prior prefix gains and short/decimal regressions remain historical evidence, not new per-call claims.

Loaded RAM497→492B. Resident working13B, declared software arena256B, written software-stack high-water17B, timed hardware peak8B and six touched zero-page bytes stay unchanged. This is a real5byte load reduction, not padding conversion; it is not a reduction in working/reserved memory. Wider native stress uses another whole-main protocol and reports hardware peak10→10; do not conflate those harness scopes.

The other27profiles and all four matched first-class ABI/arena examples are exact controls. Both static and stack sources are freshly measured; the paired examples contribute2048additional before/after executions. Affine static/stack remain1049/1023B and685056/702112cycles; comparisons637/669B and254294/268504cycles. Static counterparts are not changed to make the stack result look better.

Three host/corpus fixtures improve: nested_stack243→238B and11647→11359cycles; closed_affine_recurrence_stack1406→1400B and139475→137019cycles; stack_direct_byte_conditions736→733B and1480→1468cycles. Total fixed356input corpus delta−14B/−2756host cycles, with353PRGs/347of350host metrics exact. The original321inputs improve by8B/300cycles this round, now totaling−6662B/−124590host cycles against the saved original baseline. The35additive inputs remain separate:6B/2456cycles saved this round. Corpus sums are not whole-application speedups.

Both complete tic-tac-toe programs and Spreadsheet are byte/ASM/label/map-exact R252. Their previous actual native/interactive VICE proof transfers by exact image identity; no fresh application timing gain is claimed.117source archives,103module PRGs/818sidecars retain identity and public contracts. No source/example narrowing, flags, new language syntax, git mutation or subagents.

## Verification

- 1644full unit/report tests and28targeted Debug tests pass. The first filtered run only discovered three wrappers; explicit root import now makes this module's25substantive tests discoverable under the filter. Do not count wrapper-only success as feature coverage. Two old whole-pass-null expectations now permit exact independently proved local changes while still retaining the mismatched final load and adding a fresh-store/source-register-clobber negative. Unsupported/observer/alias paths remain negative.
- 458752actual pinned-Peddle opcode pairs cover all256byte values,64status combinations including decimal and four hardware SPs: absolute/indirect ORA/TXA/TYA plus dead-NZ deletion before CMP, including page crossings. Actual raw AXYP/SP and unchanged memory/no writes agree. These are conditional opcode equivalence tests, not normal application benchmarks.
- 183948fresh actual normal-CLI whole-source pairs retain every actual call boundary without trace projection.6934520boundaries and24427016complete parameter bytes per phase compare raw CPU/HWSP/FP/SP/full typed values.3467260real JSRs and6934520own return bytes per phase remain. Every ordered ordinary/HW write, full source data objects, physical arena/ZP/free RAM outside the image union, outer CPU and independent outputs agree. JSR payload bytes are independently checked against each actual PC+2/SP, then normalized only by the same actual static call-site/SP/byte role; CPU reads always use raw memory. Both phases already have the accepted prefix; do not use the older last-logical-call projection. The original all-n checker correctly rejected existing static prefixes during an initial profile-script routing attempt; it stays unchanged and prefix-aware checks are used explicitly.
- Actual wrong-register and live-return-SEC fault images reject. The SEC fault preserves final output/outerCPU/data and both ordered write journals, but fails the real source return carry boundary. Fault runs are excluded from normal counts.
- Full host241passes/571compile failures/9runtime failures/109smokes, all350metrics recorded;74assembler sections; one settled two-image VICE batch with36binary/decimal source cases and4plan steps pass. Only BASIC SYS is redirected at equal width by the external VICE harness; generated original code/data remain exact and actual main/JSR/RTS/full FP/SP assertions run. The first decimal-probe build had an incorrect library path; logs are retained, corrected probe built before VICE launched. No compiler or Xcode-license failure occurred.

The final freeze audit caught a logging collision: fault runs shared a cases path with the normal checker, which derives its journal path from that name. Fault cases now have separate copies. The affected canonical151428case cohort was rerun, restoring BOTH aggregate output and original accepted journal SHA256 exactly; the other normal cohorts stay unchanged. The accepted cohort remains183948distinct cases. See `normal-journal-recovery.json`; no compiler change or relaxed hash check was used.

Initial2B-placement artifacts, test-discovery/expectation diagnostics, opcode-fixture correction and before/after histories remain under round253. The first opcode fixture accidentally initialized an indirect cell for its absolute deletion case; correction changes the test setup only. Final compiler/source binding is authoritative, not provisional binary hashes.

## Next work

Prioritize a substantial loop transformation or application-wide proof consumer, not more small frame/tail cleanups. A concrete candidate is hoisting invariant finite pixel predicates into a loop-carried bit mask: current inlined glyph tests repeat cell/selection decisions across9pixels. Evaluate a generic typed finite-predicate family and its real cost first; preserve every source formal/public ABI and require explicit actual-value/live-flag correspondence if the private inline boolean representation changes. Existing caller padding may cover code/storage, but no saving is claimed before normal images execute correctly.

A second candidate is per-origin/use pointer bounds instead of the current whole-frame/global-index envelope, tied to an existing hot application consumer. Preserve full scalar widths and unchecked runtime indexes; enum/array declarations do not license member/length narrowing. The existing unsigned native range analysis may help. Use measured dynamic benefit and reusable coverage versus implementation, verification and maintenance effort; large application gaps remain.
