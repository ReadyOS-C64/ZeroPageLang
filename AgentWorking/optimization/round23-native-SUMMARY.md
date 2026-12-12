# R23 boolean materialization native proof

419,200 paired calls,209,600 D-set; no slower native cases. The262,144 exhaustive calls cover every byte pair for AND/OR in both D states. The157,056 remaining probes cover all64 flag patterns at byte/word boundaries, ordered side effects and negative controls.

| Source | Before bytes | After bytes | Before entry cycles | After entry cycles | Before enter/body/leave | After enter/body/leave |
| --- | ---: | ---: | ---: | ---: | --- | --- |
| asm | 193 | 193 | 324 | 324 | 133/85/106 | 133/85/106 |
| effects | 621 | 602 | 1678 | 1651 | 436/986/256 | 436/959/256 |
| resident | 879 | 812 | 1006 | 943 | 133/767/106 | 133/704/106 |
| unused | 234 | 234 | 650 | 650 | 274/210/166 | 274/210/166 |
| values | 824 | 757 | 1802 | 1718 | 701/710/391 | 679/648/391 |
| volatile | 473 | 454 | 341 | 335 | 76/206/59 | 76/200/59 |

CPU A/X/Y/P/SP remains exact; independent positive paths require C=1 and V/I/D preservation. Source labels/counters remain; all named source objects/canaries and ordered XOR/CIA effects pass. ASM193bytes and unused234bytes are unchanged.

Signed storage is tested only with supported equality/inequality. No unrelated decimal frame-address arithmetic is included. Main entry cycles include startup/cleanup, skip intercepted assertion instructions and exclude final top-level RTS. Complete hashes/commands/scopes are frozen in provenance.json.
