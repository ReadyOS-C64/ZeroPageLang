# R308 • Fewer argument stores per board

The [measurements](optimization/round308-display-arguments.json)
compare the R307 compiler at `abe67f1` with the new default compiler.
All sources are unchanged. Each game loses 22 bytes and saves 316
cycles per board, including the two stores moved outside the loop.
The change applies to the closed display pipeline with a verified
nonempty loop and private static calls.

| Measurement per game | Original before → after | Idiomatic before → after |
|---|---:|---:|
| PRG bytes including header | 6,453 → 6,431 | 6,618 → 6,596 |
| Mapped code bytes | 6,081 → 6,059 | 6,250 → 6,228 |
| Startup cycles, 32 pairs | 544,768 → 534,656 | 541,760 → 531,648 |
| Keyboard cycles, 272 pairs | 13,814,180 → 13,574,336 | 13,741,981 → 13,502,137 |
| Renderer cycles, 4,608 pairs | 43,750,304 → 42,294,176 | 44,372,384 → 42,916,256 |
| Display cycles, 10,240 pairs | 168,881,136 → 165,645,296 | 168,969,712 → 165,733,872 |
| Cell cycles, 81,920 pairs | 130,835,832 → 130,508,152 | 131,163,512 → 130,835,832 |

Renderer cycles fall 3.33% and 3.28%. Keyboard cycles fall 1.74% and
1.75%. The domains overlap. Hardware stack peaks stay at 16 bytes for
keyboard and 6 for rendering. The maps retain 243 and 239 static frame
bytes respectively, 19 scratch bytes, 95 read-only data bytes and
one runtime data byte each. No zero-page or stack allocation changes.

## How it works

[Oscar64's argument analysis](https://github.com/drmortalwombat/oscar64/blob/1a4bd50982a344c7726cd77745258796c3dd5cbb/oscar64/InterCode.cpp#L13928-L13996)
propagates required argument bytes backwards. The join at line 13966
uses the true successor twice in the pinned revision. Our forward
analysis tracks which bytes and register values may still differ,
following both successors independently. It draws on the
[non-aliased store check](https://github.com/drmortalwombat/oscar64/blob/1a4bd50982a344c7726cd77745258796c3dd5cbb/oscar64/NativeCodeGenerator.cpp#L38206-L38270)
and [Prog8's flag and IO checks](https://github.com/irmen/prog8/blob/e3e7ab57a03561d92c0123267afaf3eb4fe2b941/codeGenCpu6502/src/prog8/codegen/cpu6502/AsmOptimizer.kt#L654-L695).

* Five stores to four private argument bytes are overwritten before
  any read. Two invariant stores now use the existing color-page and
  cursor producers once per board. Keep the index store. More aggressive
  R307 trials left different scratch bytes at GETIN.
* Removing the redundant three loads and seven stores saves 36 cycles
  per cell. Nine cells minus eight cycles for the two moved stores
  gives 316. A standalone cell saves four cycles.
* The first inner loop visit follows a proven zero initialization.
  After an increment, consider both header edges. Follow JSRs and
  actual split code through jumps and returns. Reject unresolved
  aliases, unverified indirect traffic, reads before overwrite,
  unrecognized register consumers and alternate entry points.
  If any guard fails, retain the earlier placement. Public interfaces
  and stack ABI paths stay outside this transformation.
* The unpacked edit introduced one new taken-branch page penalty in
  the original and three in the idiomatic game. Repacking against the
  incoming branch PCs and checking final indexed addresses saved a
  further 28 and 44 cycles in the respective keyboard suites.

## Evidence

The [replay](../scripts/verify_display_arguments.py) rebuilds every
candidate byte from the baseline and its label mapping. It checks
one-sided operations, scratch at GETIN and exits, register consumers,
paired reads, screen and color writes, formals, real return addresses
and hardware journals. The two frozen layout files record R306's
post-placement instruction widths and owners, object ranges and
function bindings. R307 preserved both binaries. Two independent runs
produced identical results. All 1,394,214 main native pairs, 20,480
display pairs, 131,072 prefix pairs and 262,144 export controls passed.
The verifier rejected all 18 corrupted images. Occupancy passed
399,036 cases per game. Both installed-equivalent images passed all
46 interactive VICE steps with normal interrupts and KERNAL input.

All 26 static, stack and control profiles were unchanged across
17,086 paired inputs. The static verifier now recognizes a unique
TAX followed by PLA or TYA and RTS for its low-return mutation.
All 147,834 static pairs passed. Only the games changed among 41 CLI
emissions and among 552 production images. The host run passed 247
language, 571 compile rejection, 9 runtime rejection and 109 smoke
cases. Across 362 corpus entries the delta is −44 bytes, with all
356 timed entries and 853 module sidecars unchanged. The 319 sources
matching R137 total −9,644 bytes and −136,465 host cycles. The
keyboard and renderer suites measure the games separately.

The run also passed 1,805 Zig tests, 46 Python tests, optimization
report checks, 96 demos, 74 section checks, both spreadsheet builds
and 45 installed image comparisons. See [replay instructions](../docs/testing.md).

## Next size experiment

Replaying the [step experiment](optimization/round306-step-probe.py)
on the new emissions with the R308 binding found that deleting the
53-byte routine alone costs 759 and 2,116 keyboard cycles. All 272
cases per game slowed. Packing restored the prior timings. Removing
34 adjacent fill bytes as well gave experimental sizes of 6,344
and 6,509 bytes at unchanged keyboard timings. The compiler still
emits those 87 bytes. Both live table ranges require relocation checks.
