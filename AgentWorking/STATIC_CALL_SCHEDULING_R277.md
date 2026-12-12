# R277 · Direct arguments for explicit static calls

Baseline [R276](RELATIVE_WORD_TRANSPORT_R276.md) at `973d6b7` in the canonical
GitHub checkout. All comparisons here use the same ZeroPage sources, integer
widths, ABI choices and input grids on both compilers. The measurements cover
real calls through normal CLI images. No new flags or source changes.

## What the compiler learned

Oscar64's [call alias invalidation](https://github.com/drmortalwombat/oscar64/blob/1a4bd50982a344c7726cd77745258796c3dd5cbb/oscar64/InterCode.cpp#L895),
[store alias checks](https://github.com/drmortalwombat/oscar64/blob/1a4bd50982a344c7726cd77745258796c3dd5cbb/oscar64/InterCode.cpp#L3043)
and [inner-loop analysis](https://github.com/drmortalwombat/oscar64/blob/1a4bd50982a344c7726cd77745258796c3dd5cbb/oscar64/InterCode.cpp#L22424)
distinguish values whose storage can escape, overlap or change across calls.
This builds on the [three-compiler study](OSCAR64_OPTIMIZER_ARCHITECTURE_2026-12-11.md).
In ZeroPage, a single exclusion from zero-page placement was also preventing a
caller from writing a private argument directly into its existing cell.

* Keep `abi_root`, reachability, physical typed formals, call targets and
  frame plans intact. Only the scheduling consumer can use the new fact.
  Recheck effective policy, recursion, retained unknown calls, assembly,
  storage owner, scalar width and identity. Reject exports beyond main,
  module clients/providers, placements, software-stack and managed ZP programs.
* Audit retained address-taking, dynamic pointer origins, source indexing,
  symbolic indexed operands, native controls, movable image and page-one
  observation. Fixed numeric indexing needs its full physical footprint.
  A test with an unchecked table index exposed a missing exclusion in the
  prototype. The table moved from $085d to $0847. The final compiler
  reproduces the full 98-byte R276 image for that example.
* Validate the producer's complete capture and copy sequence. For each
  candidate, prove distinct visible RAM and no access to the destination
  or omitted temporary before the old copy phase ends. Calls and unresolved
  effects block moving a value across them. Later arguments can still qualify.
* Use STA/STX straight from the expression. Keep the final byte staged.
  For a final word reload the high byte after all retained copies so that
  A/N/Z match at this stage. Later forwarding and callee input liveness can
  eliminate the reload where safe. No assumption of identical unused
  registers at call entry. Every parameter is still present at the JSR.

## Results

Cycle totals cover the full grid per ABI. Positive percentages are reductions
in cycles. PRG bytes include the two-byte load address. Working RAM is resident
working storage in the image, already counted in PRG size. The last two
columns are static / stack in bytes. Every stack image and time stayed exact.

| Workload | Cases per ABI | Static cycles R276 → R277 | Fewer cycles | Static PRG | Stack cycles | Stack PRG | Working RAM | HW peak |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| Branch | 257 | 1,729,845 → 1,512,045 | 12.59% | 307 → 294 | 1,424,970 | 310 | 19 / 16 | 7 / 6 |
| Leaf | 225 | 129,635 → 122,953 | 5.15% | 376 → 358 | 130,861 | 382 | 17 / 13 | 6 / 6 |
| Nested | 225 | 151,029 → 138,290 | 8.43% | 484 → 447 | 147,372 | 494 | 23 / 13 | 9 / 8 |
| Word sum | 224 | 4,482,752 → 3,384,736 | 24.49% | 393 → 318 | 4,967,872 | 436 | 21 / 13 | 9 / 9 |
| Word expression | 224 | 6,816,416 → 5,718,400 | 16.11% | 437 → 362 | 7,940,672 | 479 | 23 / 13 | 11 / 10 |
| Affine sums | 256 | 685,056 → 669,696 | 2.24% | 1,049 → 1,005 | 702,112 | 1,023 | 29 → 27 / 2 | 4 / 4 |
| Mixed comparisons | 256 | 254,294 → 249,174 | 2.01% | 637 → 623 | 268,504 | 669 | 14 / 2 | 4 / 4 |
| Division | 5,687 | 40,393,951 → 40,098,227 | 0.73% | 503 → 461 | 41,062,943 | 553 | 29 → 25 / 23 | 8 / 8 |

Of 14,708 timed pairs, 7,303 improved and 7,405 tied. Division also ran
the original static 5,879-case domain including the 192 extra status/SP runs,
41,785,183 → 41,479,475 cycles. No per-input regressions. The lifecycle
touches two distinct zero-page bytes for static and six for stack. Each
software-stack arena still reserves 256 bytes. Peak hardware usage is
unchanged. Scratch removal accounts for the two working RAM reductions.
The branch benchmark still favors stack for cycles.

## Evidence and limits

* [Case histories and footprints](optimization/round277-static-call-scheduling.json)
  bind source hashes, compiler hashes, actual images, every cycle comparison,
  hardware peaks, working memory, ZP ranges and software stack writes.
  Real-call and word-context calibrations include 40 additional typed traces
  per compiler. Preserve the distinction between stack write coverage and
  allocated capacity.
* [Independent Peddle comparison](optimization/round277-static-call-native.json)
  covers 147,834 static pairs, 147,783 faster and 51 tied. These overlap the
  timing grids. Both word programs ran every 16-bit seed for count one and
  16 edge seeds for every count. Each profile also varied initial status
  and hardware SP, including wrap. Arithmetic starts with D clear.
  The harness observed 5,536,666 calls including its caller and 20,797,138
  formal bytes per side. Whole-run instructions fell from 212,567,424 to
  176,873,940 across this deliberately uneven verification grid.
* Check typed arguments, return order, full A/X/Y/P/SP at returns, final
  static frames, port journals, non-call pushes, hardware stack reconstruction
  and each relocated return payload. Check the independent output oracle.
  The native peak includes the extra outer caller. This allows private
  scratch and intermediate store timing to change. Five corruptions failed
  as expected, including a status change with the correct output. The older
  recurrence fault test now removes the emitted STX high-byte write.
  [Reproduction commands](../docs/testing.md#explicit-static-call-scheduling)
  run the native checks without VICE.
* 8 focused Debug tests, 1,745 ReleaseSafe tests, 28 Python tests and all five
  report build steps passed. Host verification ran 247 language successes,
  571 expected compile failures, nine expected runtime failures and 109 smoke
  cases. All 362 images, 356 host timings and 853 module sidecars match R276.
  The original R137 comparison is −6,933 bytes and −130,532 host cycles over
  319 matching sources. Two migrated memory/DLL inputs remain separate.
  Inherited R274 allocation changes remain provisional.
* 96 demos, 74 section checks, both spreadsheet targets and test fixtures
  built. All 552 production PRGs match the saved R275 hashes, including
  the two games. Of the 41 previously surveyed profiles six changed.
  The two additional word pairs are measured separately. No new application
  speedup or competitor ranking follows from these results.
* [VICE](optimization/round277-static-call-vice.json) ran 16 plans, 144 cases
  and 32 successful steps with normal interrupts. The $2000 launcher redirects
  BASIC SYS, retains every native code and data byte, calls the original main
  and checks every output byte and restored software pointers where applicable.
  Two initial runs shared a second-resolution log directory. Reran word sum
  stack separately, then verified all 16 distinct manifest hashes and plan IDs.
  Full application VICE coverage carries forward by exact image identity.
* The installed ReleaseSafe compiler matches the verified candidate by
  SHA-256. Rebuilding all 45 profiles reproduced the PRGs, assembly, labels
  and maps after excluding only the output path.

## Next measurement

Two consecutive calls to the same leaf in the stack word programs repeat a
saved frame link and pointer setup. Earlier cleanup removes the intervening
restores. A late equality analysis can see the second setup. The same leaf
also has another valid frame location, so a single global callee address
cannot establish this. See [exploratory measurements](optimization/round277-stack-probes.json)
for the branch-page cost and the remaining proof work. These are experiments
on reassembled copies and contribute zero to the accepted gains above.

## Follow-up on measurement speed

After freezing the R277 data at `758268c`, the Python calibration runner now
copies an immutable 64 KiB RAM seed per case and combines activity bits with
a full-width integer OR. A fixed-size conversion at the end preserves zero
tails. All per-access, boundary, expected output and hardware checks remain.
Replayed all 29,416 executions on the same binaries and Peddle libraries.
All 4,620 real/word measurements and 2,048 loop measurements matched exactly.
The 22,748 division executions yielded the byte-identical 12,734,185-byte
resource report, SHA-256
`e9c457fb67ccbeb12147b8a9fdc53399eb6b19132e25923b66371e3b2abba52d`.
The 30 Python tests and five optimization report build steps passed.

An old/new/new/old timing of the 896 word cases in one Python process took
9.566, 0.344, 0.343 and 9.570 seconds. The measured calibration phase is
about 27.9× faster here. This excludes compiler invocations and separate
typed trace checks. All reported 6502 cycle counts are unchanged. The new
runner SHA-256 is
`fe953f7e3c71a59e5feffe985d1213afcea732d96b1667bd4f14754e99342e06`.
Use fresh output directories because calibration inputs include runner hashes.
