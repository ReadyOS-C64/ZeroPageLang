# Round 29 independent branch A proof

Pinned before `a02737bf4a94318621187647c2a7cbd7e8036d2d1d94f6ccb95d9685d370e40b`; after `90951b5f8a84a39ff17bb1c670f593487f7505e27784a44af5d6c94104aa738d`. Pure producer `e1893d7d149f1e33ba6b45a32a03b6ff1c6b6ace309cd331c7dc549047f21490`.

- **835,584 paired native cases, including 417,792 D-set.** These comprise 688,128 synthetic graph pairs (344,064 D) and 147,456 real compiler source-function pairs (73,728 D). The 27 rejected unsafe textual mutations are separate checker mocks.
- All 42 actual-production-pass graphs run every byte value and all 64 C/Z/I/D/V/N combinations. All eight branches use forward/backward layouts. Exact A/X/Y/P/SP, all 256 ZP bytes, every frame byte, result and live caller stack match. Independent branch-path A/store oracles cover positive cases; alias, header bypass, co-label, fallthrough, control/address/data, unknown-code, ASM and ROM-boundary controls decline. CMP-zero BCC is mathematically never taken; zero-A/NZ restoration is exercised by other taken edges. Final regeneration with the frozen producer emits all 42 identical after assemblies, followed by final checker replay.
- Three private CLI programs use default/scratch/scalars allocation. Each runs fold/search/filter on all 256 parameters and 64 flag combinations. Independent XOR/array-search/filtered-index oracles pass, as do exact CPU, every individually named source/frame byte, all ZP, stack and application canaries. All six focused before/after assemblies contain no ADC/SBC, so D-set probes do not rely on relocated decimal address arithmetic. No focused kernel slowdown.
- Six complete source entry pairs (12 runs) include the three core variants. All 43 core assertion hooks and five focused hooks pass; actual user-callee-entry CPU/source objects, source bytes before cleanup, normal BASIC142 restoration and raw final AXYP/SP pass. Core entries use D=0 because their source pointer arithmetic uses the binary ABI. Only explicitly pointer-typed source parameters use named-object identities. Final native top RTS is not executed; its six cycles are excluded.
- Actual CLI trace stages have triple complete-PRG identity to fresh pinned compiles and frozen actual outputs. Independent edge/canonical-memory checks prove 30 replacements across six native programs and **74 replacements across 27 of 288 corpus programs**. All 103 module/placement controls are binary-identical.
- The complete final-to-final significant assembly audit permits **only** those exact selected LDA-to-ORA#0 substitutions. Every other instruction, directive, data byte declaration, label order, zero-page policy/claim binding, parameter decision and lifecycle plan is identical. No capture-store, data or claim membership deletion appears; no opaque generated-region masks are used. Source and helper label names are preserved.

Native full-entry cycles (includes lifecycle and leave, excludes final RTS):

| Program | Before | After |
| --- | ---: | ---: |
| focused default | 2930 | 2834 |
| focused scratch | 2930 | 2834 |
| focused scalars | 3084 | 2988 |
| core default | 578022 | 568816 |
| core scalars | 562415 | 553364 |
| core scratch | 576787 | 568051 |

The old fourteen call-only fixtures are omitted because they do not exercise this counted-loop producer. No R29 VICE run; the last actual stock-ROM/SYS/RTS gate remains R25. ROM graph controls prove producer decline using Peddle's RAM model, not actual ROM service behavior.

Exact sources, compiler/PRG/verifier hashes, actual stage manifests, and graph generation identity are in `round29-native-provenance.json`; raw private artifacts are under `build/branch-a-qa-agent/` and `build/x-trace-agent/round29/`.
