# R24 CFG dead values native proof

435,584 total paired probes:419,200 source probes(209,600D) and16,384 synthetic graph probes(8,192D). Separate source/graph counts are retained. No slower native cases.

Six frozen R23 source files were compiled with exact R23 before3f33fa0485e435ecfd7c26290d675ad595399251239fe71a289550eb318840e6 and R24 afterafe3ec5b8dcd12350a0942b254ce099bd8c70bee43a4e1f2be3d26a5309e4ae8. All beforePRGs match accepted R23 afterPRGs. All source objects, exactCPUflags, ordered effects and entry restoration pass;12 extra entry-only probes compare full endpointAXYP/SP and all named objects.

| Source | Before bytes | After bytes | Before entry cycles | After entry cycles |
| --- | ---: | ---: | ---: | ---: |
| asm | 193 | 193 | 324 | 324 |
| effects | 602 | 578 | 1651 | 1642 |
| resident | 812 | 721 | 943 | 877 |
| unused | 234 | 234 | 650 | 650 |
| values | 757 | 666 | 1718 | 1652 |
| volatile | 454 | 426 | 335 | 327 |

32 graph pairs invoke the actual pure CFG pass:14 transformed,18 unchanged controls,17 instructions removed. They cover all-path diamonds/shared joins, one-live-path cases, partial A/X/Y and physical flag liveness, index reads/stores, PHP/BIT/RMW, cycles, calls/returns, mode/unknown/computed/cross-section/ASM barriers, and ordered stateful MMIO reads whose X/Y values are overwritten.

Actual production CFG SHA0574d88c8230aa09d6ab7529fb74f03498f64ff34f3cc80919ee09bcc784c898; generator SHA04944f8f9c7fe51abd16bea8af95f5748cae1e7a0b305624783a52620e74eb5a; manifest SHA12bbff4de8ac8c09d8bb420f31945b2ce3ccd56f39de34b4c75990977416c0ae.

Native functions/graphs enter at real emitted labels withSP=$F9 and stop before the final top-level RTS; nested JSR/RTS execute. Full app entries include the main RTS and lifecycle cleanup. Timings exclude intercepted assertion instructions and final top-level RTS. All physical CPU bits compare exactly; applicationRAM/ZP and live caller stack are checked without broad masks. No VICE/ROM claim.
