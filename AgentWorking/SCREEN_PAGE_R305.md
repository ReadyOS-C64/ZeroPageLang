# R305 · Carry the screen page in X

The two complete games now use **40 fewer cycles per binary cell**
and 360 fewer per board. Both unmodified sources produced exactly the
screen-page trial images from [R304](PRIVATE_WORD_WRITES_R304.md) at
`1323bd5`. The [measurement record](optimization/round305-screen-page.json)
includes the image hashes, cycle totals, stack peaks, controls and
separate size experiment.

| Peddle domain | Original R304 → R305 | Idiomatic R304 → R305 |
|---|---:|---:|
| Startup to first input, per run | 17,384 → 17,024 | 17,290 → 16,930 |
| Keyboard, 272 cases | 14,087,420 → 13,814,180 (−1.94%) | 14,015,221 → 13,741,981 (−1.95%) |
| Render, 10,240 cases | 172,567,536 → 168,881,136 (−2.14%) | 172,656,112 → 168,969,712 (−2.14%) |
| Board, 4,608 cases | 45,409,184 → 43,750,304 (−3.65%) | 46,031,264 → 44,372,384 (−3.60%) |
| Cell, 81,920 binary and decimal cases | 132,474,232 → 130,835,832 | 132,801,912 → 131,163,512 |
| PRG / loaded bytes | 6,654 / 6,652 unchanged | 6,819 / 6,817 unchanged |
| Hardware stack peak, startup / play | 10 / 16 unchanged | 10 / 16 unchanged |

The loop consumes two bytes of existing padding. Zero-page use, data
and frame addresses stay fixed. Static frame spans are 243 and 239 bytes,
including eight bytes of alignment in the idiomatic image. Both retain
19 scratch bytes and one runtime byte.

Against the [R278 images](optimization/round279-loop-calls.json) with
the same source hashes, the original and idiomatic programs respectively
use 31.39% and 31.50% fewer keyboard cycles, 44.91% and 44.56% fewer
board cycles and 864 and 858 fewer PRG bytes. These are ZeroPage
baselines. Cross-compiler performance remains to be measured.

## How the compiler proves it

[Oscar64's loop carry analysis](https://github.com/drmortalwombat/oscar64/blob/1a4bd50982a344c7726cd77745258796c3dd5cbb/oscar64/NativeCodeGenerator.cpp#L51401-L51518)
moves carry setup out of loops when predecessor edges establish the
right value. [Prog8 checks intervening register and memory effects](https://github.com/irmen/prog8/blob/e3e7ab57a03561d92c0123267afaf3eb4fe2b941/codeGenCpu6502/src/prog8/codegen/cpu6502/AsmOptimizer.kt#L469-L492)
before reusing an index. Here the mask branch determines the carry
that reaches the color address addition. Y stays zero for both stores.

1. [The new check](../src/codegen/tass64/screen_page.zig) follows the
   closed application placement and rotation proofs. It bounds the
   immutable seed for every byte input and checks the monotone strides
   against the actual table. The games reach at most 542 + 82 = 624.
   The maximum allowed offset is 1,023. Check both entry jumps,
   observers, the exact earlier loop and all external label addresses.
2. The [shared emitter](../src/codegen/tass64/rotate_publication.zig)
   adds four to X on the binary entry. Low-byte carry still increments
   X. STX writes the screen page. LDA, STA and TXA preserve mask carry,
   so ADC adds 212 with carry clear or 211 with carry set. This saves
   six cycles per pixel. Entry costs eight cycles and exit costs six.
3. CPY supplies carry for SBC #4. For X in 4 through 7 this restores
   the offset high byte with carry set and overflow clear. TAX can
   change Z relative to CPY. DEY overwrites it before any consumer.
   The checker verifies that difference exactly and requires identical
   A after the original pointer load. The decimal path remains intact.

## Evidence

* [Peddle replay](../docs/testing.md#replaying-r305-screen-page-carry)
  ran 1,656,358 primary pairs plus 20,480 render and 131,072 prefix
  pairs. No regressions. The binary loops crossed 173,834 pages and
  matched 6,541,596 pre-write reads per side. All 18 injected faults
  failed as intended. The installed compiler reproduced the proof.
  A separate occupancy suite covered 399,036 binary cases and seven
  faults per game. Two interactive VICE plans passed all 46 steps.
* All 14,708 static and stack inputs, 900 XOR controls and 147,834
  overlapping static replays tied. The host corpus changed only the
  two games out of 362 inputs. All 356 host timings and 853 module
  sidecars matched. All 550 other production artifacts matched,
  including the spreadsheet. The 319 comparable R137 sources remain
  down 9,198 bytes and 136,465 cycles. R274 stays provisional.
* ReleaseSafe passed 1,802 Zig tests. The host suite passed 247
  language tests, 571 expected compile failures, nine runtime failures
  and 109 smoke cases. All 46 Python tests, five report steps, 96 small
  demos, 74 section fixtures and both spreadsheet disk formats passed.
  All 45 installed artifact sets matched.

## Next size experiment

The [assembly probe](optimization/round305-size-probe.py) removes the
unused standalone glyph code and keeps its three parameter bytes.
Simple removal saved 201 bytes but slowed all 272 keyboard cases
in each game by 1,518 and 690 aggregate cycles. Padding in the
original order left savings of 29 and zero bytes. Searching whole
routine orders recovered all 201 bytes in both games at identical
keyboard timings. The trial PRGs are 6,453 and 6,618 bytes.

The compiler still needs a proof that the private routine has no
remaining entry or observer and that every moved reference is safe.
The experimental images omit the standalone helper entry used by the
direct kernel test. Keep independent coverage of that source behavior
and every retained entry. No size saving from this trial is counted
in R305.
