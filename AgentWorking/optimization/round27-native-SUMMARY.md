# R27 dead private capture-write proof

46,208 native pairs pass:10,560focused(5,280D),18,240reused(8,640D),17,408private supplements(8,704D);22,624D total. No slower native cases. Raw pre-JSR andexitAXYP/SP, every active source/formal object, retained/read capturebytes and typed pointer identities compare exactly. Only independently proved unread private capturebytes may differ/disappear.

Private supplements cover all256 byteinputs atall64flags, a publicword ABI retaining highread while lowstore disappears, and an orderedCIA volatile producer. Allsource/formal stores and producerloads remain.17verifier-only textualmocks reject read/RMW, escape/alias, producer/formal/MMIO and source-overlap deletion; partial low/high cases accepted. Private source text is embedded in provenance for reproduction.

14standalone symbolic pairs remove19stores and7logicalcapturewords. The separate288corpus audit removes638stores and139logicalwords across88artifacts, actualPRGdelta−2022bytes.92ASM/module/placement guardedprograms remain binary-identical.12deadcaptureclaims disappear, no new claim memberships observed; addresses/benefits may rerank. These logicalword counts are not a nominal PRG-byte formula.

Generated lifecycle changes are not blanketignored: policy-derived ownership/init/restore masks are checked in actualPeddle runs with distinct callerCPU/ZP seeds, exact read/write footprints, snapshots and register restoration.104fixture and176corpus lifecycle componentexecutions pass. Only validated generated code/declaration bindings are normalized; every other meaningful user/helper instruction/data line remains identical except the approved private stores/words.

26entry phase-runs compare active source/formal objects at mainRTS before borrowed storage release and exact finalCPU state aftercleanup. Every phase restores its142BASIC callerbytes, except the reserved application test intentionally keeps$20=A5 and checks other141.

| Family/source | Before entry cycles | After entry cycles |
| --- | ---: | ---: |
| focused/mixed | 1868 | 1778 |
| focused/reserved | 727 | 727 |
| focused/values | 1335 | 1335 |
| reused/alias | 1768 | 1768 |
| reused/asm | 605 | 605 |
| reused/boundaries | 1484 | 1484 |
| reused/module | 467 | 467 |
| reused/nested | 1710 | 1710 |
| reused/resident | 1275 | 1053 |
| reused/values | 2514 | 2325 |
| supplement/byte | 526 | 439 |
| supplement/partial | 531 | 528 |
| supplement/volatile | 596 | 509 |

The one retainedcorpus regression is146170→146193(+23) in bounded_reduction: main_expected moves$0A07→$09FE adding42indexed-read penalties; main_counts$09FF→$09F6 removes7, and3removedSTA save12. +42−7−12=+23. Both28hooks/27equalityassertions pass, no branch-page penalty orreduction-kernel cyclechange.

Pins: before5ff2000987a753555fe799cbac626f83466bbe60c7f37809cf5553ecefc8a28e; after11c63d92a8b47e8142dce5a19c4beca9d53ad6712dbdd3b0b5bfb176e712062d. Native/final-entry timings exclude finaltop-levelRTS and intercepted assertion instructions; nestedJSR/RTS andmainRTS+cleanup execute. NoR27VICErun orROMclaim; R25hardware evidence remains separately scoped.
