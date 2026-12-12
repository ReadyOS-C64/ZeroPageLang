# R322 • Reuse the high argument after a partial sum

The [R321](ENTRY_ADD_R321.md) change leaves X holding the right
operand's high byte. ADC and PHA preserve X. A following LDX of
that byte is unnecessary when an immediate successor LDA replaces
N/Z. The pass requires that LDA to read the right low byte. Labels,
comments and flag users break the match. The hardware stack is
disjoint from the proved frame. If the extra deletion would introduce
a branch page crossing, the optimizer retries the R321 layout.

| Expression | PRG bytes | Peddle cycles | Fewer cycles | Since R318 | Working RAM | Hardware peak | Software write high water |
|---|---:|---:|---:|---:|---:|---:|---:|
| Static | 329 → 326 | 4,598,176 → 4,470,304 | 2.78% | 7.90% | 23 | 10 | 0 |
| Stack | 374 → 371 | 5,232,704 → 5,104,832 | 2.44% | 4.77% | 13 | 10 | 16 |

Three calls save 12 cycles per iteration. Each ABI improves 208
of 224 cases. Zero-trip cases tie. Loaded RAM falls by three bytes
and all other measured footprints are unchanged. Across all 26
profiles, 416 of 17,086 cases improve and 16,670 tie. Three of 14
additional relocated builds improve. See the [measurements](optimization/round322-reuse-high.json).

## Verification

* The [checker](../scripts/verify_argument_copy.py) with `--reuse-high`
  checks X against the live frame at the original reload and the new
  low read. Both sides execute real calls and retain their registers,
  flags, argument bytes and stack contents at the boundaries. It
  passes 142,272 pairs including 2,304 decimal-mode pairs. All 16
  damaged binaries fail. R321's 284,544 pairs pass with the updated
  checker, as do the 147,834 static comparisons.
* 1,817 Zig tests, 46 Python tests, optimization report tests, 96
  demos, 74 section checks, both Spreadsheet builds and 234 VICE
  cases over 52 normal IRQ steps pass.
* All 362 host fixtures, 853 module sidecars and 552 production
  controls are unchanged. All 45 installed images match the candidate.
  The 319 unchanged-source comparisons with R137 retain savings of
  10,267 PRG bytes and 136,532 cycles. The six division profiles are
  unchanged this round.

## Next experiment

[Oscar64 rotates quotient bits through carry](https://github.com/drmortalwombat/oscar64/blob/1a4bd50982a344c7726cd77745258796c3dd5cbb/include/crt.c#L576-L602).
The [trial](optimization/round322-quotient-probe.py) moves the
quotient shift to the join after subtraction. The [results](optimization/round322-quotient-trial.json)
save three bytes per build and 189,210 cycles per 5,687 binary inputs.
Verify that the actual compiler selector preserves the final flags
and scratch bytes in both decimal states before adopting it.
