# R24 conservative CFG dead immediate values

Implemented only `src/codegen/tass64/cfg_dead_values.zig`. Integration and native
proof remain owned by main/QA. API:

```zig
pub fn rewrite(allocator: std.mem.Allocator, assembly: []const u8) !Result;
// Result { assembly: []u8, stats: Stats }
// Stats { removed, loads_removed, carry_removed, bytes_saved: usize }
```

The input is borrowed; the returned assembly is owned and must be freed. A
no-match result is an exact owned copy. No source syntax, flags or ABI changes
are introduced.

## Exact removal subset

Only literal-byte-immediate `LDA`, `LDX`, `LDY`, and operand-free `SEC`/`CLC` can
be removed. The initial literal subset accepts the instruction model's numeric
values 0..255, leaving address/relocation expressions and unsupported immediate
shapes intact. No other instructions are removed or rewritten. In particular,
memory reads/writes, stack operations, comparisons, branches, jumps and status
mode changes all retain their original spelling and order.

Each candidate starts with its complete output mask: A/X/Y plus N/Z for a load,
or C for carry setup. Analysis follows every possible successor with the
remaining mask. Each instruction's reads are checked **before** killing its
written outputs. Thus CMP reads A even though it overwrites C/N/Z; BIT also
reads A, indexed accesses read their index register, PHP observes physical
flags, and ADC/ROR can observe carry. Removing only A while leaving an observed
Z/N effect is never sufficient.

A candidate is removed only when every reachable path overwrites all remaining
outputs before reading any of them. No constant-branch inference is attempted.
Conditional branch flag reads are checked before following both target and
fallthrough; a previously killed flag no longer blocks that path. A direct JMP
has one successor. Labels/comments are transparent and always retained.

## Control-flow boundaries

Only uniquely defined, simple symbolic direct targets with zero offset are
followed, within the same code-section scope. Duplicate/missing/computed labels,
indirect transfers and cross-section targets fail closed. Function/runtime code
section starts and ends are barriers. Non-code sections and unsectioned content
outside declared sections are not optimization candidates. Standalone assembly
without section markers uses one implicit scope for focused unit fixtures.

Calls, returns, unknown instructions/addressing and I/D/interrupt-mode barriers
make every surviving output live. No interprocedural/interrupt/register ABI
assumption is used to cross them. The pass does not write I/D/V or assume decimal
mode is clear. It does not treat a volatile read as removable even if another
load later overwrites its value.

DFS memoization is by `(line, remaining output mask)`, with explicit visiting/dead
states. A cycle reached while outputs remain live is a conservative keep. A
shared diamond suffix already proved dead can be reused. An overwrite before
entering a cycle may complete a proof without traversing the cycle. The DFS
uses a heap work stack rather than unbounded host recursion.

Candidates are considered in reverse order and proofs skip instructions already
selected for removal. An earlier deletion therefore never relies on a later
instruction that this pass already removed. All mutation remains in private
selection/output buffers until successful completion.

Any retained inline-assembly marker disables the entire pass. Main also applies
the existing module/placement gates before invoking it, because relocation
metadata cannot silently become attached to a different instruction. The pass
must run before ZP relocation and preserve all source labels/counter sequences.

## Intended R23 cleanup

```asm
    lda #0
    sec
    jmp false
false:
    lda #0
    sec
    rts
```

The first LDA and SEC are dead: the unchanged direct jump reaches instructions
that overwrite A/N/Z and C before RTS observes the final CPU state. The second
load/carry setup remain live. Conversely, a branch on Z before the second load,
or a path that returns/uses A without overwriting it, prevents removal.

## Verification and remaining proof

Ten substantive private tests plus four imported instruction-model tests pass:

- literal/index/carry outputs, complete final state and progressively removed
  chains;
- both-dead and one-live diamonds, shared joins, cycles and unresolved/ambiguous
  targets;
- read-before-kill, N/Z/C branch reads, ADC/ROR/PHP/BIT and X/Y addressing uses;
- R23 intermediate boolean LDA/SEC leftovers across direct jumps;
- retained MMIO reads even when overwritten, retained stores/stack/control flow,
  calls/returns, unknown syntax, mode changes and global ASM;
- code-section boundaries, preserved labels/comments, idempotence and exact byte
  statistics;
- every allocator failure point, releasing partial graph/memo/work/output
  storage. Allocating-writer WriteFailed is normalized to OutOfMemory only in
  the fault-injection test adapter.

```sh
../zeropage-tooling/bin/zig test src/codegen/tass64/cfg_dead_values.zig \
  --cache-dir build/zero-page-agent/cfg-cache \
  --global-cache-dir build/zero-page-agent/global-cache
```

Log: `build/zero-page-agent/cfg-unit.log` (14/14). These tests establish the
selection/ownership rules, not actual CPU equivalence or measured improvement.
Independent paired Peddle tests must check exact AXYP/SP, named source state,
ordered volatile reads and branch paths under all flag/decimal cases. Main must
pin the same-source R23 baseline, retain no-match/control binaries and separately
report body/entry/exit and all slower cases before accepting R24 results.
