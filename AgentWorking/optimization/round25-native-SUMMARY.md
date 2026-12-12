# R25 final-word argument native and ROM proof

28,800 paired native calls:10,560focused(5,280D) plus18,240reused(8,640D),13,920D total. No slower native cases. Exactpre-JSR and exitAXYP/SP, all named sourceobjects, typedpointer identities, alias/reservation effects and guards pass. Twenty entry-only runs also match complete endpoints/namedobjects.

| Family/source | Before entry cycles | After entry cycles | Before enter/body/leave | After enter/body/leave |
| --- | ---: | ---: | --- | --- |
| focused/mixed | 1991 | 1868 | 787/753/451 | 733/714/421 |
| focused/reserved | 816 | 729 | 338/252/226 | 284/240/205 |
| focused/values | 1467 | 1335 | 598/523/346 | 544/475/316 |
| reused/alias | 1894 | 1768 | 652/866/376 | 598/824/346 |
| reused/asm | 605 | 605 | 220/249/136 | 220/249/136 |
| reused/boundaries | 1496 | 1484 | 555/594/347 | 555/582/347 |
| reused/module | 467 | 467 | 0/467/0 | 0/467/0 |
| reused/nested | 1821 | 1710 | 814/541/466 | 760/514/436 |
| reused/resident | 1280 | 1275 | 274/840/166 | 274/835/166 |
| reused/values | 2520 | 2514 | 1111/778/631 | 1111/772/631 |

Single u16/usize/i16/pointer wrapper calls save6cycles each. Retained earlybyte plus finalindirectword saves9; nested finalcall saves15. All64flags at15word boundaries include low-byte0/1/FE/FF pointers and callee parameter aliases. Reused public/software-stack/module/ASM boundaries pass; ASM/module PRGs remain identical.

Exactly one real-ROM roundtrip passed through keyboardSYS and actualRTS into ROM E147, SP F7→F9(expectedpop2), Iclear. After realCHROUT/GETIN and stockIRQ, source values81FF/DA5F remainlive; consume5BA0 enters withA=X=5B. All 142 BASIC bytes and 12 claimed bytes across six claims restore. BASIC subsequently executesPOKE/PRINT1000/READY. AllownedVICE/runnerPIDs absent after successfulharness cleanup. An earlier boot-only cwd correction executed0appcases, movedoutputsprivate and is documented separately.

Pins: R24beforeafe3ec5b8dcd12350a0942b254ce099bd8c70bee43a4e1f2be3d26a5309e4ae8; finalR25after74043c800387a49afd1c7eb3a99939ab4a316e73d09fbc2bba2f34527fff4cfb. Native timings stop before final top-level RTS; main RTS and lifecycle cleanup included, intercepted assertions excluded. ROM/IRQ workspace90–FA may change legitimately; only BASIC02–8F/actualclaims restoration is asserted. No asynchronous STOP/RESTORE/NMI guarantee.
