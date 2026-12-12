# R258: measured existing passes in pure source applications

This round admits ordinary applications without inline assembly to three existing transformations: regional control simplification, return tails and delayed pointer-store value loads. It preserves their complete source/native ownership, control, alias, IRQ/bank, public-interface and physical-observation checks. Absence of assembly contributes no additional observer or alternate entry. Module/DLL, exported non-main, configured stack/ABI/ZP/placement and unsafe origin cases retain their fallbacks. No source or ABI decision changes.

The broad prototype removed the inline-assembly requirement from every regional consumer. The fixed corpus found benefits only from these three passes. That prototype raised the pure switch fixture's compile+assembler median from 0.178120 to 0.258107 seconds (five alternating samples); both complete Tic applications were approximately equal. R258 therefore exposes `prepareSourceApplication` to the three measured consumers, while `prepare` retains the previous scope for the other consumers. Both APIs use one implementation of the actual certificate. Their output postvalidation uses the same admission as their input. This staged rollout avoids repeated analyses with no demonstrated target benefit. Host timings are local noisy measurements, separate from target cycles. The broad prototype, including its timings and output, remains unaccepted history under `build/opt-after/round258/broad-prototype-*`.

The final restricted rollout's five alternating compile+assembler medians are 0.174009→0.194957 seconds for the pure switch fixture (about21ms,12.0% added host time), 1.333837→1.341567 for original Tic and 1.630217→1.644226 for idiomatic Tic (both below1% variation). These are separate noisy local probes, not a controlled cross-prototype speedup claim. The remaining pure-source host cost is a recorded tradeoff, not hidden by target-cycle savings.

The existing 356-source corpus has twelve changed images. Ten saved host inputs improve by 3–75 cycles, totaling 171 cycles across those distinct inputs (an inventory sum, not an application percentage); two saved inputs have equal timings. Loaded bytes remain unchanged for all 356 inputs. Return tails/jump threading remove executed jumps; fixed-width replacement/tail fill retains every mapped span and non-code storage allocation. `poke` and `touch` additionally expose the existing store scheduler, removing one static PHA/PLA pair each. This is hardware-stack traffic, not a software-stack ABI or reserved-memory saving.

| Existing input | Before cycles | After cycles |
|---|---:|---:|
| switch_scalars | 1950 | 1875 |
| enum_struct_extra | 909 | 906 |
| enums | 390 | 375 |
| loops_calls_conditions_extra | 1682 | 1673 |
| scalar_if_expressions | 1395 | 1377 |
| optionals_scalars | 1244 | 1238 |
| volatile_pointer_indexing | 775 | 768 |
| operator_precedence_extra | 799 | 793 |
| optimization_loop_invariants | 5448 | 5420 |
| 03_functions | 7092 | 7088 |

The complete original and idiomatic Tic applications and Spreadsheet are exact accepted R257 PRG/ASM/labels/normalized maps. All thirty original static/stack call profiles and four first-class paired examples are also exact. Their accepted 7070 profile cases and 2048 paired executions, memory, arena, ZP and stack evidence transfer explicitly by image identity. No fresh timing, complete-application improvement or competitor parity is claimed for them. Preserve R257's application gains and all older regressions without counting them again.

Verification includes the complete checked root and host suites, assembler section checks, four substantive new pure-source unit tests with Debug checks, and targeted Peddle execution of 25 unchanged declared scalar/enum/bool/optional functions. The focused test runs 4,217,008 before/after pairs through real JSR/RTS, including all single-word values and optional tags/payloads, selected multi-parameter domains, eight seeded CPU states and SP0/127/249/253, binary and additional decimal cases. It compares exact raw AXYP/SP, ordered writes, final actual dirty memory and hardware peak, and validates actual own return bytes. Selected functions must actually be leaves. Pointer, IO and other called functions retain their full original host-fixture coverage; they are not described as exhaustively covered by this scalar checker. No source, CPU, native-read or flag substitution is used. Independent actual CMP→BIT carry-only and RTS→BRK faults must fail that checker. Four new unit tests cover unchanged complete declarations/calls, public/configured/physical exclusions, native entries/unknown notes and both pure store-scheduling consumers.

One settled VICE batch checks the two changed small-demo plans (`03_functions` and `06_module_main`), eight successful steps with normal IRQ/KERNAL. Prior complete-application VICE proof transfers by exact image identity. Original 321-source pre-optimization/prior-round history and 35 additive inputs stay separate; source archives and module/sidecar controls remain checked. Final source-bound compiler, per-input deltas, final compile costs, all counts and acceptance hashes are recorded in `optimization/round258-pure-application-regions.json` and `build/opt-after/round258/`.

This is a small reusable coverage improvement. It does not close the large application gaps. Next select and implement broader pointer/formal invariance across real calls, or substantial residual software-stack work, by dynamic savings versus complete proof/maintenance effort. Do not spend another round sweeping unchanged pure consumers or cleaning incidental padding. The user's loop/recurrence, software-stack and complete-application priorities remain controlling.
