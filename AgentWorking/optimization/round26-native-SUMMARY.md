# R26 unused call-storage proof

28,800 native pairs pass:10,560focused(5,280D) and18,240reused(8,640D),13,920D total. Complete raw preJSR/exitAXYP/SP, all named sourceobjects, typedpointer identities, application reservations and alias guards remain correct. Native instruction/cycle totals are unchanged. Twenty entry-only endpoints also match completeCPUstate and allnamedobjects. No R26VICE run.

Two distinct storage audits passed:

-11 standaloneQA artifacts:8changed,9 canonical2-byte words removed,18declaredbytes.
-288 acceptedcorpus artifacts:63changed,92 canonical2-byte words removed,184declaredbytes; actualPRGs also shrink184bytes, with no growth and all recordedhost cycles unchanged.

All symbolic instructions/operands and every other significant assembly line remain identical after deleting only unusedcompiler:scratch zeropage_call_arg_N label+.word0 pairs. All liveZPclaims and source/function/other data records match.92 guardedASM/module/placement corpus artifacts remain byte-identical.

Zero own-name uses alone is insufficient. Independent bounds checks reject cross-base capture refs, othercompilerScratch escapes and explicitdirect sourceobject out-of-bounds refs. Claimed postZP address aliases are verified2Bcells, not confused withaddress-taking. Fourteen private textualmocks check unsafe/safe cases separately from nativecase counts.

Two corpus words remainconservatively retained:many_item_pointers arg0 andoptimization_switch_results arg1. They were not forced out or omitted from reports; no own-symbol use orpostZPescape was observed, but productionstorage/layout proof declinedremoval.

Exact beforeR25 pin74043c800387a49afd1c7eb3a99939ab4a316e73d09fbc2bba2f34527fff4cfb; afterR26 pin5ff2000987a753555fe799cbac626f83466bbe60c7f37809cf5553ecefc8a28e. Final nativefunction topRTS is not executed orcounted; nestedJSR/RTS execute, fullmain entries include mainRTS+cleanup, assertionhooks checked/intercepted.9/10 standaloneentry times unchanged; reserved729→727 due torelayout. No CPUflags orblanketRAM/frame masks.
