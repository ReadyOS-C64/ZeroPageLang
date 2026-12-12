# Round 30 independent CFG identity proof

Before compiler `90951b5f8a84a39ff17bb1c670f593487f7505e27784a44af5d6c94104aa738d`; after `209eb8883c852e44140c566b81a5d20d48383b13095f29c8f032d0270e7d52ed`. OLD CFG hash `0574d88c8230aa09d6ab7529fb74f03498f64ff34f3cc80919ee09bcc784c898`; NEW CFG hash `c9ac6cf84d815e03778493ecafaea670328aa33bd306b8829d134aa8457e1fe3`.

**2,828,096 paired native cases pass, including 1,413,792 D-set pairs.** Each pair executes both pins: 5,656,192 individual before/after phase executions. Entry runs and the actual ROM app are separate counts.

| Matrix | Paired cases | D-set pairs |
| --- | ---: | ---: |
| 90 OLD/NEW CFG assembly graphs | 1474560 | 737280 |
| Three loop functions × three allocation modes | 147456 | 73728 |
| Masked/widened word operations × three allocation modes | 1205568 | 602784 |
| Actual ROM-source fold kernel | 512 | 0 |

Graph inputs pass through the same frozen R29 branch producer before OLD and NEW CFG, so inherited literal/carry cleanup is excluded from the new delta. Every graph covers all 256 A/input bytes and all 64 physical C/Z/I/D/V/N combinations. Exact AXYP/SP, all 256 ZP bytes, all 256 stack bytes, full C000–C2FF RAM and every frame byte match. The 90 graphs include all 42 branch shapes adapted to a real later NZ kill; ORA0/EOR0/AND255 with live A/formal stores, comparisons/BIT, flags/PHP, diamonds, cycles, mode/call/unknown/ASM barriers, volatile read order and progressive deletion. New graph delta: 44 identities plus one newly enabled literal, each independently proved. The separate checker rejects 24 unsafe textual mutations and accepts five positive controls; these are not native pairs.

The word matrix exhausts every u16 in binary and decimal modes for `value & 0x81ff`, `value | u8`, and `value ^ u8`, then tests 15 word boundaries at every flag combination with four byte masks. Independent bitwise oracles, complete raw CPU, every source/formal byte, all ZP, caller stack and application guards pass. Selected edge cases may overlap exhaustive-domain inputs; counts describe executions, not unique input triples. All focused bitwise/loop assemblies contain no ADC/SBC. Core whole entries and the ROM fold use D=0 for binary address-ABI scope.

Nine complete source entry pairs (18 phase runs) pass: all core 43 hooks and focused loop/word hooks, source objects before storage release, raw postcleanup CPU, actual user-callee CPU, typed identity only for source pointer parameters, and normal BASIC142 restoration. A separate modeled ROM entry pair (two runs) intercepts CHROUT/GETIN and advances one jiffy; it is not actual ROM/IRQ evidence. Final native top RTS is not executed; its six cycles are excluded.

Actual pipeline stages have triple complete-PRG identity: trace output equals fresh production-pin output and frozen actual output for ten native sources and all 288 corpus programs. An independent 6502 read/write liveness proof checks every deleted candidate against the final surviving CFG, using NZ alone for an unchanged-A identity. It checks reads before writes, both branch successors, cycles, unknown control, calls/returns and section/mode boundaries. Final CLI delta is 43 native and 107 corpus identity deletions; every other raw assembly line, comment, instruction, data directive, label order, zero-page claim/policy, parameter fact and lifecycle plan is identical. All 103 module/placement corpus controls are binary-identical. No source-memory, flags or generated-region masks are used.

The official two corpus timing regressions (+10/+11 cycles) and six-byte runtime padding offset remain recorded in `round30-regressions.json`. Targeted function matrices have no slower cases; those are a different scope.

Exactly **one actual stock-ROM roundtrip** passes. Keyboard SYS2061 establishes a real ROM caller; CHROUT/GETIN and stock IRQ advance jiffy 51→52 while live parameters remain 81FF/DA5F. Fold input is 5BA0, consume/result is 5BA8 with A=X=5B. All 142 BASIC workspace bytes and all 14 claimed bytes across seven claims restore. Actual RTS reaches E147 with SP F7→F9 (expected pop2), I clear and port01=37; BASIC then performs POKE marker A8 and PRINT1000/READY. The ROM image benefits from one EOR0 deletion executed nine times; its numeric KERNAL calls make the R29 producer decline, so no R29 loop win is claimed here. R28 forwarding was already in the before pin.

The actual ROM driver observes SYS/live/fold/consume/return registers; it does not have a separate pre-leave CPU checkpoint. Exact main-return→cleanup AXYP preservation is independently asserted by native entry and modeled-ROM proofs. KERNAL workspace may legitimately change; only normal return is covered, with no asynchronous STOP/RESTORE/NMI guarantee. Owned VICE PID40694 and harness PID40689 are observed absent; both driver and harness exit zero. No second app run occurred.

Durable evidence: `round30-native-{graphs,loops,logical-words,rom-source,entry-partitions,provenance}.json`, `round30-cfg-proof.json`, `round30-alias-validator.json`, and `round30-targeted-vice{,-provenance}.json`. Exact compiler/source/PRG/stage/verifier hashes, real commands and private raw paths are in the provenance files. Raw artifacts remain under `build/cfg-identity-qa-agent/` and `build/x-trace-agent/round30/`.
