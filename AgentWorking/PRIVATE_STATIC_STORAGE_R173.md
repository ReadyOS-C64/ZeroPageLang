# R173: reclaim unread private scalar storage

R173 removes the physical storage of scalar locals already proved completely
unread by R171. Their source computations and assignment records remain. The
compiler reuses the full proof on its actual assembly, then requires a unique,
exact-width canonical byte/word allocation. Other storage and public interfaces
retain fallback. There is no source syntax, compiler flag or calling-convention
change.

| Original primary workload | PRG bytes R172 → R173 | Working RAM bytes | Peddle cycles |
| --- | ---: | ---: | ---: |
| Static branch | 329 → 329 | 27 → 27 | 1,520,053 unchanged |
| Static leaf | 251 → 249 | 25 → 23 | 1,191,365 unchanged |
| Static nested | 323 → 317 | 35 → 29 | 2,260,053 unchanged |
| Stack branch | 346 → 346 | 24 → 24 | 1,633,029 unchanged |
| Stack leaf | 279 → 279 | 19 → 19 | 1,497,375 unchanged |
| Stack nested | 411 → 411 | 19 → 19 | 3,464,976 unchanged |

Default static nested falls 315→313 bytes / working RAM 29→27. Default static
branch/leaf and all default stack and expression-chain profiles are unchanged.
All fourteen original source hashes remain. The data-only shrink has no cycle
change in any benchmark case, including zero iterations and page-boundary inputs.
Software/hardware stack usage, actual written bytes and ZP claims remain.

The 344-program saved corpus loses 98 bytes across 28 programs, reclaiming 75
scalar declarations. No measured program slows. The sole cycle change, 804→803
in `control_flow_returns`, is a favorable branch-page relocation. Independent
instruction stepping validates its ten assertion hooks and pass, accounting
for all eleven intercepted JSR/RTS pairs, and proves every other timing category
unchanged. Original 321-program R137–173 cumulative savings are 4,714 bytes /
63,887 cycles. These corpus totals remain separate from long-running matrix
measurements.

## Physical storage and source identity

An elided local has no physical assembler symbol. Its assembly comment records
owner, binding, former label spelling and width, and existing zero-byte source
assignment comments retain computed byte values. The physical map drops the
label and bytes. It does not alias an elided local to the next live object or
claim an address for an allocation that no longer exists. Source frame plans
and emitter inventory still describe original source identities/events.

The pass requires the entire object to be unread, uniquely owned, scalar, in
ordinary private static storage and exactly one canonical `.byte 0` or `.word 0`
allocation. Oversized, padded, noncanonical, coalesced, escaped or unproved
allocations remain. Parameters, return storage, scratch and all software-arena
allocations remain. Exports beyond main, modules/DLLs, placements, physical
image/stack observers and unsupported memory effects retain the previous path.
The final compaction is part of the same immutable-input store proof; it is not
a later deletion based solely on trusted-looking comments.

## Verification

Seven new tests cover exact byte/word deletion, a live adjacent word, oversized
and noncanonical declarations, aliases, either half's reads/RMW, indexing,
escapes, public/physical observers and missing source locals. Final unit results
are 1,193 Zig tests and fourteen report tests. The isolated boolean backend
composition test now includes final storage reclamation. Its boolean pass still
preserves every label independently; final deletion must match an actual
recorded canonical scalar data declaration, preserving every control/helper
label and all other declarations.

The native verifier independently plans typed source identities, distinguishes
logical cells from allocated bytes in each phase, and assembles test-only labels
byte-identically. It audits the exact old declaration/extent, missing new symbol,
every retained data declaration, size reduction and each retained symbol's
compacted address. Source assignments and logical values at every JSR/RTS still
agree, while old allocated dead bytes remain untouched canaries. Every retained
resident byte compares through exact relocation spans, and all ordinary/arena
memory checks remain. No broad physical mask or guessed alias is introduced.

The full 229 language pass / 571 compile-fail / 9 runtime-fail / 109 smoke host
suite and 74 section fixtures pass. The final evidence retains 6,397,952 fresh
compiler/source/ABI paired executions, original actual-main and arena boundary
runs, independent benchmark timing traces, five logical/allocation corruptions
and focused VICE. Raw arithmetic implementation is unchanged; its prior proof
is not counted as fresh execution here. Two wrong/missing source assignments
must fail despite equal results, registers, calls and I/O. Wrong width, missing
allocation identity and a lost live declaration must fail geometry auditing.

An initial native run was discarded when the geometry checker was strengthened;
the final run uses one frozen verifier. The SHA audit and byte-identical report
replay gate acceptance. Debug host wall-time samples retain the alternating
before/after protocol and dispersion; they are separate from target cycles.

Before compiler: R172 `c04f7fd4a14f5245ed1f786516185c4a87fa0c95b631cb520128226b0e78df9d`.
After compiler: R173 `76cc37e1b03143c6e83ae51b4872780f39beb5e74225632040020adef03df6e7`.
Raw artifacts are under `build/opt-after/round173/`; durable reports/harnesses
and isolated patch are under `AgentWorking/optimization/round173-*`.

Next runtime target: specialize a word shift whose high byte is known zero.
The nested benchmark's first widened-byte shift currently uses ASL/TAY/TXA/ROL/
TAX/TYA. With X proved zero and C/NZ proved dead after the packet, ASL/TAY/BCC/
INX preserves A/X/Y and source assignment values in five bytes, saving one byte
and four or five cycles. Keep every fallback and use a separate scratch label
namespace. This is a measured-output candidate, not an implemented gain.

Debug host compile wall-time samples are roughly flat for small controls: static
branch/leaf/nested medians change -0.19%/-0.19%/-0.54%; primary stack
branch/leaf/nested -0.33%/-0.21%/+1.01%. Retain dispersion and concurrent-load
limitations; these local samples do not establish a host speed guarantee.

A subsequent separate raw shift prototype verifies 1,048,576 paired executions
with one byte / four or five cycles saved, plus nonzero-X and live-flags negative
witnesses. It has not been integrated into the compiler and is not included in
R173 measured gains or fresh test counts. See the R174 prototype artifact.
