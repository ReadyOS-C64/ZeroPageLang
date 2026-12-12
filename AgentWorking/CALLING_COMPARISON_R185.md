# R185: refreshed pinned calling comparison

This round changes no compiler code. It compares the frozen R184 compiler with
pinned Oscar64 1.32.273 and Prog8 12.3.5 on the same branch, leaf and nested
source algorithms and ordinary RAM ports used in R151. Every original source
hash matches R151. Both Oscar64 settings and both Prog8 launchers reproduce all
12 previous counterpart PRGs, every per-case metric and all memory footprints.
The six ZeroPage images and metrics reproduce frozen R184 exactly.

| Workload / cases | ZeroPage static PRG / cycles | ZeroPage stack PRG / cycles | Oscar64 Os and O3 PRG / cycles | Prog8 no_sysinit PRG / cycles |
|---|---:|---:|---:|---:|
| Branch / 257 | 314 / 1,387,169 | 342 / 1,551,624 | 208 / 448,967 | 292 / 1,063,678 |
| Leaf / 225 | 241 / 1,105,605 | 277 / 1,465,215 | 191 / 342,606 | 306 / 1,540,127 |
| Nested / 225 | 314 / 2,187,157 | 398 / 3,220,591 | 235 / 901,144 | 386 / 2,897,247 |

PRG sizes include load bytes and startup. Stock Prog8 uses the same timed cycles
and 73 more PRG bytes: 365/379/459. Only named benchmark entry through its RTS is
timed; startup/teardown, fixed launcher shims, write/read footprints and stack
costs remain separately recorded. These are source-workload comparisons, not a
claim that different languages expose the same ABI or volatile-I/O semantics.
ZeroPage's benchmark entry explicitly declares static ABI; helpers use normal
static or explicit stack. Oscar64 retains only the benchmark as noinline and
optimizes the inner functions normally. Prog8 uses basicsafe. Native options
and source policies remain visible. No latest-release or general parity claim.

ZeroPage static leaf/nested use 28.2%/24.5% fewer cycles than Prog8; static branch
uses30.4% more. Stack leaf uses4.9% fewer, branch45.9% more, nested11.2% more.
Oscar64 still uses substantially fewer cycles: ZeroPage static costs2.43–3.23
 times its timing, stack3.46–4.28 times. Closing that gap remains the goal.

| Original ZeroPage profile | R151→R184 PRG bytes | R151→R184 cycles | Fewer cycles |
|---|---:|---:|---:|
| Static branch | 353→314 | 1,587,502→1,387,169 | 12.62% |
| Static leaf | 314→241 | 1,964,185→1,105,605 | 43.71% |
| Static nested | 436→314 | 3,856,170→2,187,157 | 43.28% |
| Stack branch | 363→342 | 1,699,697→1,551,624 | 8.71% |
| Stack leaf | 326→277 | 1,974,905→1,465,215 | 25.81% |
| Stack nested | 561→398 | 5,664,921→3,220,591 | 43.15% |

These gains span optimizer rounds after this source family's R151 baseline.
R185 itself introduces no performance gain. The expression-chain and broader
corpus histories retain their own baselines; they are not merged into this table.

Default-entry controls omit only the benchmark convention declaration. Their
actual static entry ABI and original protocols remain separate:

| Default-entry profile | Branch PRG / cycles | Leaf PRG / cycles | Nested PRG / cycles |
|---|---:|---:|---:|
| Static | 256 / 1,371,235 | 213 / 1,182,365 | 302 / 2,499,277 |
| Stack | 342 / 1,551,624 | 277 / 1,465,215 | 398 / 3,220,591 |

These source-policy choices are not interchangeable compiler improvements.
Their 1,414 timing cases are retained from SHA-verified R184 evidence, with
unchanged source hashes independently checked against R151.

Memory costs remain explicit. Primary static working RAM is27/21/29 B;
stack24/19/19 B plus its separately reserved256 B arena. Stack written high water
is3/4/17 B. Primary hardware peaks are static6/4/6 B and stack6/6/8 B. Timed ZP
use is static2/2/2 B, stack3/3/4 B; total distinct use is static2 B, stack6 B.
Oscar64 timed ZP use is2/3/7 B, lifecycle9/10/14 B, hardware4 B. Its linker map
retains a4096-byte native stack range; the traced workload's populated memory
and actual hardware cost are separate from that reservation. Prog8 timed ZP is
13/10/10 B, lifecycle17/14/14 B, hardware6/6/8 B; declared BSS and variable/scratch
ranges remain in JSON. Do not infer allocated memory from code size or timed
ZP touches. [R184](IDEMPOTENT_POINTER_STORES_R184.md) gives current working RAM
and access ranges beside both conventions.

Verification freshly executes4,242 protocol calls across18 images. An additional
54 executions of existing zero/one/255-count cases use a second Peddle stepping
bridge. They replay actual SYS startup, timing boundary and teardown from seeded
unknown RAM, allow only the same launcher ROM shims outside timing, reproduce
integer outputs and exact saved cycles/instructions, and attribute costs by
opcode/category/PC. They are repeated cases, not new distinct inputs. Twenty-one
source copies, every command/artifact, pins, Oscar64 headers and runner evidence
are frozen. Final audit checks319 unique hashes and byte-identical report replay.
[Primary machine record](optimization/round185-pinned-calling-comparison.json),
[profiles](optimization/round185-profiles.json) and
[final audit](optimization/round185-final-audit.json).

The profile changes the optimizer priority. In the seedFFFF/count255 leaf case,
ZeroPage static spends7,142 cycles in transfers versus Oscar64's1,020, and4,662
in loads versus22. Its single timed JSR costs only6 cycles; removing calls alone
cannot close the25,442 versus7,952-cycle gap. ZeroPage nested static spends12,338
cycles in stores and11,732 in transfers, versus Oscar64's4,613 and2,040. Stack
nested spends19,737 in stores,19,461 in loads and6,138 in JSR/RTS. These categories
identify executed costs; none is automatically removable.

Oscar64's actual nested listing carries derived affine values through the loop:
its Y/X pair advances the four-times-index term by4, and T2 advances the salt
term by1. This points toward loop strength reduction after private inlining,
register value retention, and promotion of eligible hot storage within explicitly
owned ZP. ZeroPage's static leaf is already inlined, so redundant register/value
traffic is also a direct target. Keep these independent steps small and measured.

The immediately visible safe candidate is an idempotent TAY after TYA and CLC
with no intervening register/NZ clobber. The actual static leaf contains that
sequence after its low-zero-add marker. Prove the same byte and N/Z definition,
including all predecessors and logical source markers, before deleting it.
Broader dead-producer cleanup must retain virtual source consumers and raw
call/return registers/flags. Then target loop-carried affine values and larger
private effect summaries; avoid an endless sequence of benchmark-only rewrites.

Compatibility benchmarks retain their original ZP policy. Additional managed
ZP profiles must be separate source artifacts, keep BASIC/KERNAL/interrupt and
normal-return restoration contracts, and measure both call conventions. They
cannot silently replace these original source-policy baselines.
